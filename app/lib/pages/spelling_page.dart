import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../models/word.dart';
import '../services/audio_service.dart';
import '../widgets/spelling_card.dart';

/// 【拼写练习页】独立于生词本
/// ------------------------------------------------------------------
/// 从生词本 Tab 的「拼写练习」卡片进入，练的是**已复习过的词汇**
/// （reviewCount ≥ 2 的学习记录，见 StudyService.reviewedWords），
/// 与生词本里星标收藏的词没有任何关系：
///   · 每进入一个词 / 切换下一词，自动朗读这个词（卡片里也常驻大播放按钮）；
///   · 拼对后**不自动跳词**，必须用户自己点「下一个」；
///   · 拼错时输入框下方显示正确拼写，用户重新输入即消失；
///   · 只读本地词库，不写任何学习记录，不影响艾宾浩斯排期与每日复习池。
/// ------------------------------------------------------------------
class SpellingPage extends StatefulWidget {
  /// 待练习的已复习词汇
  final List<Word> words;

  const SpellingPage({super.key, required this.words});

  @override
  State<SpellingPage> createState() => _SpellingPageState();
}

class _SpellingPageState extends State<SpellingPage> {
  int _index = 0;
  bool _solved = false;

  Word get _word => widget.words[_index];

  @override
  void initState() {
    super.initState();
    // 首词进入即朗读（等首帧渲染完，避免和页面转场打架）
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  @override
  void dispose() {
    AudioService.stop();
    super.dispose();
  }

  void _play() {
    if (!mounted || widget.words.isEmpty) return;
    AudioService.playWord(_word.word);
  }

  void _onSolved(bool ok) {
    if (ok == _solved) return;
    setState(() => _solved = ok);
  }

  /// 手动切换下一词（只有拼对后按钮才可点）
  void _next() {
    if (!_solved) return;
    if (_index + 1 >= widget.words.length) {
      _finish();
      return;
    }
    setState(() {
      _index += 1;
      _solved = false;
    });
    // 【切换下一词自动播放读音】
    _play();
  }

  Future<void> _finish() async {
    final total = widget.words.length;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('拼写练习完成 🎉'),
        content: Text('本次拼写了 $total 个已复习单词。\n'
            '拼写只做输出练习，不写入学习记录；复习（A/B）照旧在首页 Review 里发起。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('好的'),
          ),
        ],
      ),
    );
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.words.isEmpty) return _emptyView();
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // 磨砂需要背后有内容可模糊，放两团光晕打底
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
                    child: SpellingCard(
                      // 换词时重建卡片状态（清空输入、清空提示）
                      key: ValueKey('spell-${_word.id}-$_index'),
                      word: _word,
                      onPlay: _play,
                      onSolved: _onSolved,
                    ),
                  ),
                ),
                _bottomBar(context),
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
    final total = widget.words.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 6.h, 18.w, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
            visualDensity: VisualDensity.compact,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('拼写练习',
                        style: TextStyle(
                            fontSize: 13.sp, fontWeight: FontWeight.w600)),
                    SizedBox(width: 8.w),
                    Text('第 ${_index + 1} / $total 个',
                        style: TextStyle(fontSize: 11.sp, color: sub)),
                  ],
                ),
                SizedBox(height: 6.h),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4.r),
                  child: LinearProgressIndicator(
                    value:
                        total == 0 ? 0 : (_index + (_solved ? 1 : 0)) / total,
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
              Text('剩余 ${total - _index - (_solved ? 1 : 0)}',
                  style: TextStyle(fontSize: 11.sp, color: sub)),
              SizedBox(height: 4.h),
              Text('拼对后手动进入下一个',
                  style:
                      TextStyle(fontSize: 10.sp, color: sub.withOpacity(0.8))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    final isLast = _index + 1 >= widget.words.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 16.h),
      child: SizedBox(
        height: 50.h,
        child: ElevatedButton.icon(
          onPressed: _solved ? _next : null,
          icon: Icon(isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
              size: 20),
          label: Text(
            _solved ? (isLast ? '完成练习' : '下一个') : '拼对后才能进入下一个',
            style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            disabledBackgroundColor:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.white.withOpacity(0.08)
                    : Colors.black.withOpacity(0.06),
            disabledForegroundColor: AppTheme.subText(context),
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r)),
          ),
        ),
      ),
    );
  }

  Widget _emptyView() {
    return Scaffold(
      appBar: AppBar(title: const Text('拼写练习')),
      body: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 30.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.keyboard_alt_outlined,
                  size: 52.w, color: AppTheme.subText(context)),
              SizedBox(height: 14.h),
              Text('还没有复习过的单词。\n先完成几次复习，把词过一遍再来拼写。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14.sp,
                      height: 1.6,
                      color: AppTheme.subText(context))),
              SizedBox(height: 18.h),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('返回'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
