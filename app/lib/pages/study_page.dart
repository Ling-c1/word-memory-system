import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../core/constants.dart';
import '../models/word.dart';
import '../services/ab_scheduler.dart';
import '../services/notebook_service.dart';
import '../services/study_service.dart';
import '../services/audio_service.dart';
import '../services/tts_service.dart';
import '../widgets/review_flip_card.dart';

/// 背词页（【AB 间隔调度】）
///
/// 四张入口共用同一套卡片与状态机，只是队列来源不同：
/// 1. 词本详情 → StudyPage(bookId: x)              ：该词本的复习 + 新词
/// 2. 首页 Learn → StudyPage(bookId: x, newOnly)   ：先在弹窗里选词本，只学新词
/// 3. 首页 Review → StudyPage(reviewOnly: true)    ：跨词本只复习，数量由弹窗决定
/// 4. 生词本 → StudyPage(notebookOnly: true)      ：只背生词本里的词（独立于每日复习池）
///
/// 交互：点「认识 / 不认识」→ 卡片自动翻转展示音标 + 释义 → 稍候自动切下一词，
/// 也可以点「下一个」立即继续。
class StudyPage extends StatefulWidget {
  /// 指定词本；为空表示跨词本
  final int? bookId;

  /// 只学新词
  final bool newOnly;

  /// 只复习
  final bool reviewOnly;

  /// 本次复习上限（复习弹窗里用户填写的今日计划复习词数）
  final int? reviewLimit;

  /// 本次因超出目标而顺延到明天的数量（仅用于结束提示）
  final int postponedCount;

  /// 【生词本模块】只背生词本
  final bool notebookOnly;

  /// 【今日新学目标】本次新词上限（首页设过目标时传入，覆盖词本自己的每日上限）
  final int? newLimit;

  const StudyPage({
    super.key,
    this.bookId,
    this.newOnly = false,
    this.reviewOnly = false,
    this.reviewLimit,
    this.postponedCount = 0,
    this.notebookOnly = false,
    this.newLimit,
  });

  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage>
    with SingleTickerProviderStateMixin {
  late final AbSession _session;
  late final AnimationController _flip;

  /// 自动切下一词的计时器（看完答案后稍等再走）
  Timer? _autoNext;

  /// 答题 / 结算中，避免连点
  bool _busy = false;

  /// 当前卡片是否已翻到答案面
  bool _revealed = false;

  /// 本次作答结果（背面胶囊用）
  bool? _answeredKnown;

  /// 翻转过程中暂存的旧卡片：翻回正面的瞬间再换成下一词，肉眼看不到跳变
  AbCard? _frozen;
  bool _swapping = false;

  /// 切词动画进行中（防止「下一个」被连点两次跳掉一张卡）
  bool _advancing = false;

  int _newTotal = 0;
  int _reviewTotal = 0;
  int _doneNew = 0;
  int _doneReview = 0;
  int _doneNotebook = 0;

  /// 生词本星标状态（本地缓存，点一下立即变）
  late Set<int> _notebookIds;

  bool get _globalMode => widget.bookId == null && !widget.notebookOnly;

  @override
  void initState() {
    super.initState();
    _session = _buildSession();
    _notebookIds = NotebookService.ids();
    _flip = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _flip.addListener(_onFlipTick);
    // A 阶段才朗读：B 阶段是先看中文回忆英文，念出来就泄题了
    _speakCurrent();
  }

  @override
  void dispose() {
    _autoNext?.cancel();
    _flip.dispose();
    super.dispose();
  }

  /* ==================== 队列构建 ==================== */

  AbSession _buildSession() {
    if (widget.notebookOnly) {
      // 【生词本模块】生词独立复习：不取每日复习池，也不改艾宾浩斯排期
      final cards = NotebookService.all()
          .map((n) => AbCard(word: n.toWord(), bookId: n.bookId))
          .toList();
      _reviewTotal = cards.length;
      return AbSession(cards);
    }

    if (widget.reviewOnly) {
      // 【未复习单词顺延逻辑】只取目标数量的到期单词，其余保持到期状态顺延到明天
      final q = StudyService.buildReviewQueue(widget.reviewLimit ?? 500);
      _reviewTotal = q.words.length;
      return AbSession.fromWords(q.words, bookIdOfWord: q.bookIdOfWord);
    }

    if (widget.newOnly) {
      final q = StudyService.buildNewQueue(
        bookId: widget.bookId,
        limit: widget.newLimit,
      );
      _newTotal = q.words.length;
      return AbSession.fromWords(
        q.words,
        bookIdOfWord: q.bookIdOfWord,
        newWordIds: q.words.map((w) => w.id).toSet(),
      );
    }

    final queue = StudyService.buildQueue(widget.bookId!);
    final ordered = queue.ordered;
    final newIds = queue.newList.map((e) => e.id).toSet();
    _newTotal = queue.newList.length;
    _reviewTotal = queue.reviewList.length;
    return AbSession.fromWords(
      ordered,
      bookIdOfWord: {for (final w in ordered) w.id: widget.bookId!},
      newWordIds: newIds,
    );
  }

  /* ==================== 卡片展示 ==================== */

  AbCard? get _displayCard {
    if (_swapping) return _frozen;
    return _session.current ?? _frozen;
  }

  void _speakCurrent() {
    final card = _session.current;
    if (card == null) return;
    if (card.phase != AbPhase.a) return;
    AudioService.playWord(card.word.word);
  }

  void _onFlipTick() {
    // 翻回正面（<=0.5 时正面已经朝向用户）再换下一词，避免看到内容跳变
    if (_swapping && _flip.value <= 0.5) {
      setState(() => _swapping = false);
    }
  }

  void _toggleFlip() {
    if (_advancing) return;
    // 已经翻到答案面时，点卡片 = 直接进入下一词
    if (_revealed) {
      _advance();
      return;
    }
    if (_flip.value >= 1) {
      _flip.reverse();
    } else {
      _flip.forward();
    }
  }

  /* ==================== 答题 ==================== */

  Future<void> _answer(bool known) async {
    if (_busy || _revealed || _advancing) return;
    final card = _session.current;
    if (card == null) return;
    setState(() => _busy = true);

    // 状态机先记下这次答案（改阶段 / 打标记 / 计完成），但卡片还留在队首，
    // 这样翻面时看到的仍然是刚答的这张
    final outcome = _session.answer(known: known);

    // 选择认识 / 不认识后，自动翻转卡片展示音标 + 释义
    setState(() {
      _revealed = true;
      _answeredKnown = known;
    });
    await _flip.forward();

    // 只有 B 阶段也通过才算完成（仅 A 通过不计入已复习数量）
    if (outcome.passedBoth) {
      await _settle(card);
    }

    if (!mounted) return;
    setState(() => _busy = false);
    _autoNext?.cancel();
    _autoNext = Timer(const Duration(milliseconds: 1600), _advance);
  }

  /// 双阶段通关后的结算
  Future<void> _settle(AbCard card) async {
    if (widget.notebookOnly) {
      await NotebookService.markReviewed(card.word.id);
      if (mounted) setState(() => _doneNotebook += 1);
      return;
    }
    // 走原有艾宾浩斯：认识 → 推进到下一个复习节点
    final result =
        await StudyService.submit(card.bookId, card.word.id, StudyResult.know);
    if (!mounted) return;
    setState(() {
      if (result.isNewWord) {
        _doneNew += 1;
      } else {
        _doneReview += 1;
      }
    });
  }

  /* ==================== 切词 ==================== */

  Future<void> _advance() async {
    _autoNext?.cancel();
    if (!mounted || _advancing) return;
    if (!_session.answered) return; // 还没作答（或已经切过词了）
    _advancing = true;
    if (_busy) {
      _advancing = false;
      return;
    }
    final old = _session.current;
    // 真正挪卡片：通关出队，没通关回队尾（下次抽到时按新阶段考）
    _session.commit();

    if (_session.finished) {
      // 让答案面翻回正面再弹完成弹窗，视觉更完整
      await _flip.reverse();
      _advancing = false;
      if (mounted) _finish();
      return;
    }

    setState(() {
      _frozen = old;
      _swapping = true;
      _revealed = false;
      _answeredKnown = null;
    });
    await _flip.reverse();
    if (!mounted) {
      _advancing = false;
      return;
    }
    setState(() => _swapping = false);
    _advancing = false;
    _speakCurrent();
  }

  Future<void> _finish() async {
    // 只有"词本完整任务"才算完成当天计划；首页复习 / 新词 / 生词本不标记
    if (!_globalMode && !widget.notebookOnly) {
      await StudyService.markFinishedToday();
    }
    if (!mounted) return;

    final String content;
    if (widget.notebookOnly) {
      content = '本次生词复习 $_doneNotebook 个单词。\n'
          'A（英→中）、B（中→英）两个阶段都通过才计入完成。';
    } else if (widget.reviewOnly) {
      final postpone = widget.postponedCount;
      content = '本次复习 $_doneReview 个单词（A+B 双阶段全部通过）。\n'
          '${postpone > 0 ? '还有 $postpone 个到期单词顺延到明天，明天会继续出现在 Review 里。' : '今天的到期单词已经全部复习完。'}';
    } else if (widget.newOnly) {
      content = '本次新学 $_doneNew 个新词（A、B 两个阶段都通过）。\n学习记录已保存，联网后会自动同步到账号。';
    } else {
      content = '本次新学 $_doneNew 个新词，复习 $_doneReview 个单词。\n'
          '学习记录已保存，联网后会自动同步到账号。';
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('今日任务完成 🎉'),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context, true);
            },
            child: const Text('返回'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmExit() async {
    if (_doneNew + _doneReview + _doneNotebook == 0) {
      Navigator.pop(context, true);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出背词'),
        content: const Text('已经通过 A+B 的单词都已保存，确定退出吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('继续背')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('退出')),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.pop(context, true);
  }

  Future<void> _toggleNotebook(Word word) async {
    final added = await NotebookService.toggle(word);
    if (!mounted) return;
    setState(() {
      if (added) {
        _notebookIds.add(word.id);
      } else {
        _notebookIds.remove(word.id);
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(added ? '已加入生词本' : '已移出生词本'),
        duration: const Duration(milliseconds: 900),
      ),
    );
  }

  String get _emptyText {
    if (widget.notebookOnly) {
      return '生词本还是空的。\n背词时点卡片右上角的星星，就能把难词收进来。';
    }
    if (widget.reviewOnly) {
      return '今天没有需要复习的单词，\n可以先学点新词，或把复习目标调大。';
    }
    if (widget.newOnly) {
      return '这个词本今天的新词都背完啦，明天再来吧。';
    }
    return '今天已经没有需要学习的单词了';
  }

  String get _title {
    if (widget.notebookOnly) return '生词复习';
    if (widget.reviewOnly) return '今日复习';
    if (widget.newOnly) return '今日新词';
    return '今日任务';
  }

  /* ==================== UI ==================== */

  @override
  Widget build(BuildContext context) {
    final card = _displayCard;
    if (card == null) return _emptyView();
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // 卡片背后的光晕：磨砂玻璃需要有东西可模糊才看得出质感
            Positioned(
              left: -40.w,
              top: 40.h,
              child: _glow(
                (dark ? AppColors.primary : const Color(0xFF9DB6FF))
                    .withOpacity(0.35),
              ),
            ),
            Positioned(
              right: -50.w,
              bottom: 60.h,
              child: _glow(
                (dark ? AppColors.warning : const Color(0xFFFFD79A))
                    .withOpacity(0.32),
              ),
            ),
            Column(
              children: [
                _header(context),
                Expanded(
                  child: Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 18.w, vertical: 8.h),
                    child: ReviewFlipCard(
                      word: card.word,
                      phase: card.phase,
                      animation: _flip,
                      inNotebook: _notebookIds.contains(card.word.id),
                      answeredKnown: _revealed ? _answeredKnown : null,
                      onTap: _toggleFlip,
                      onToggleNotebook: () => _toggleNotebook(card.word),
                      // 【醒目播放按钮】卡片上的大按钮：随时可以重播当前词
                      onPlay: () => AudioService.playWord(card.word.word),
                    ),
                  ),
                ),
                _bottomBar(context, card),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _glow(Color color) {
    return Container(
      width: 220.w,
      height: 220.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withOpacity(0)]),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final sub = AppTheme.subText(context);
    final total = _session.total;
    final done = _session.completed;
    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 6.h, 18.w, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: _confirmExit,
            icon: const Icon(Icons.close),
            visualDensity: VisualDensity.compact,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(_title,
                        style: TextStyle(
                            fontSize: 13.sp, fontWeight: FontWeight.w600)),
                    SizedBox(width: 8.w),
                    Text('$done / $total 已完成',
                        style: TextStyle(fontSize: 11.sp, color: sub)),
                  ],
                ),
                SizedBox(height: 6.h),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4.r),
                  child: LinearProgressIndicator(
                    value: _session.progress,
                    minHeight: 5.h,
                    backgroundColor: AppColors.primary.withOpacity(0.12),
                    valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 12.w),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('剩余 ${_session.remaining}',
                  style: TextStyle(fontSize: 11.sp, color: sub)),
              SizedBox(height: 4.h),
              Text(
                _countLabel(),
                style: TextStyle(fontSize: 10.sp, color: sub.withOpacity(0.8)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 顶部右侧的小字：新词 / 复习各自的完成数（生词模式只显示总完成数）
  String _countLabel() {
    if (widget.notebookOnly) return '生词 $_doneNotebook';
    if (_reviewTotal == 0) return '新词 $_doneNew/$_newTotal';
    if (_newTotal == 0) return '复习 $_doneReview/$_reviewTotal';
    return '新词 $_doneNew/$_newTotal · 复习 $_doneReview/$_reviewTotal';
  }

  Widget _bottomBar(BuildContext context, AbCard card) {
    if (_revealed) {
      // 答案展示中：可等待自动切词，也可以立即继续
      return Padding(
        padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 16.h),
        child: SizedBox(
          height: 50.h,
          child: ElevatedButton.icon(
            onPressed: _advance,
            icon: const Icon(Icons.arrow_forward_rounded, size: 20),
            label: Text('下一个',
                style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r)),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 16.h),
      child: Row(
        children: [
          Expanded(
            child: _answerButton(
              context,
              label: '不认识',
              color: AppColors.danger,
              onTap: () => _answer(false),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: _answerButton(
              context,
              label: '认识',
              color: AppColors.success,
              onTap: () => _answer(true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _answerButton(
    BuildContext context, {
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 50.h,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
          minimumSize: Size.fromHeight(50.h),
        ),
        onPressed: _busy ? null : onTap,
        child: Text(label,
            style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _emptyView() {
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 30.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.task_alt, size: 52.w, color: AppColors.success),
              SizedBox(height: 14.h),
              Text(_emptyText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14.sp,
                      height: 1.6,
                      color: AppTheme.subText(context))),
              SizedBox(height: 18.h),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('返回'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
