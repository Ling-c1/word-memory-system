import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/api_client.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../db/local_store.dart';
import '../models/study_record.dart';
import '../models/word.dart';
import '../models/word_book.dart';
import '../services/study_service.dart';
import '../services/audio_service.dart';
import '../services/tts_service.dart';
import 'study_page.dart';

/// 词本详情：背诵设置（新词 / 复习上限独立）+ 词本内搜索 + 开始背词
class BookDetailPage extends StatefulWidget {
  final int bookId;

  const BookDetailPage({super.key, required this.bookId});

  @override
  State<BookDetailPage> createState() => _BookDetailPageState();
}

class _BookDetailPageState extends State<BookDetailPage> {
  WordBook? _book;
  BookSetting _setting = const BookSetting(bookId: 0);
  int _newLimit = 20;
  int _reviewLimit = 100;
  int _mode = StudyMode.reviewFirst;
  bool _saving = false;
  bool _loading = true;

  final _searchCtrl = TextEditingController();
  List<Word> _words = [];
  String _keyword = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _book = LocalStore.book(widget.bookId);
    _setting = LocalStore.setting(widget.bookId);
    _newLimit = _setting.dailyNewLimit;
    _reviewLimit = _setting.dailyReviewLimit;
    _mode = _setting.studyMode;
    _words = LocalStore.wordsOfBook(widget.bookId);
    setState(() => _loading = false);

    // 本地没缓存单词时联网拉取
    if (_words.isEmpty) {
      try {
        await StudyService.ensureWords(widget.bookId);
        if (!mounted) return;
        setState(() => _words = LocalStore.wordsOfBook(widget.bookId));
      } on ApiException {
        // 离线且无缓存时提示
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('尚未缓存该词本的单词，请联网后重试')));
      }
    }
  }

  Future<void> _saveSetting() async {
    setState(() => _saving = true);
    final setting = BookSetting(
      bookId: widget.bookId,
      dailyNewLimit: _newLimit,
      dailyReviewLimit: _reviewLimit,
      studyMode: _mode,
    );
    await StudyService.saveSetting(setting);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('设置已保存，多设备同步')));
  }

  Future<void> _startStudy() async {
    try {
      await StudyService.ensureWords(widget.bookId);
    } on ApiException {
      // 有本地缓存就继续
    }
    if (!LocalStore.hasWords(widget.bookId)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('该词本还没有单词，请先联网同步')));
      return;
    }
    final queue = StudyService.buildQueue(widget.bookId);
    if (queue.isEmpty) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('今日任务已完成'),
          content: Text('这个词本今天的新词和复习都已经完成啦。\n'
              '当前设置：新词 ${queue.dailyNewLimit} / 复习 ${queue.dailyReviewLimit}\n'
              '可以提高上限或明天再来～'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('好的'))],
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => StudyPage(bookId: widget.bookId)),
    );
    if (!mounted) return;
    setState(() {});
    _load();
  }

  List<Word> get _filtered {
    if (_keyword.isEmpty) return _words;
    final k = _keyword.toLowerCase();
    return _words
        .where((w) => w.word.toLowerCase().contains(k) || w.meaning.contains(_keyword))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final sub = AppTheme.subText(context);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final book = _book;
    return Scaffold(
      appBar: AppBar(title: Text(book?.name ?? '词本详情', style: TextStyle(fontSize: 17.sp))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(18.w, 8.h, 18.w, 120.h),
        children: [
          _summaryCard(book, sub),
          SizedBox(height: 14.h),
          _settingCard(sub),
          SizedBox(height: 16.h),
          _searchCard(sub),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(18.w, 8.h, 18.w, 12.h),
          child: SizedBox(
            height: 52.h,
            child: ElevatedButton.icon(
              onPressed: _startStudy,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text('开始背单词', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _summaryCard(WordBook? book, Color sub) {
    final learned = book?.learnedCount ?? 0;
    final total = book?.wordCount ?? 0;
    return Container(
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(book?.name ?? '', style: TextStyle(fontSize: 18.sp, color: Colors.white, fontWeight: FontWeight.w700)),
          SizedBox(height: 6.h),
          Text('共 $total 词 · 已学 $learned · 待复习 ${book?.dueCount ?? 0}',
              style: TextStyle(fontSize: 12.sp, color: Colors.white.withOpacity(0.85))),
          SizedBox(height: 14.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : learned / total,
              minHeight: 7.h,
              backgroundColor: Colors.white.withOpacity(0.25),
              valueColor: const AlwaysStoppedAnimation(Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _settingCard(Color sub) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 16.w, 16.w, 10.w),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('背诵设置', style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
          SizedBox(height: 4.h),
          Text('新词与复习上限互相独立，设置会保存到账号', style: TextStyle(fontSize: 11.sp, color: sub)),
          SizedBox(height: 14.h),
          Row(
            children: [
              Text('每日新词上限', style: TextStyle(fontSize: 13.sp)),
              const Spacer(),
              Text('$_newLimit 个', style: TextStyle(fontSize: 14.sp, color: AppColors.primary, fontWeight: FontWeight.w600)),
            ],
          ),
          Slider(
            value: _newLimit.toDouble(),
            min: 1,
            max: 200,
            divisions: 199,
            label: '$_newLimit',
            onChanged: (v) => setState(() => _newLimit = v.round()),
          ),
          Row(
            children: [
              Text('每日复习上限', style: TextStyle(fontSize: 13.sp)),
              const Spacer(),
              Text('$_reviewLimit 个', style: TextStyle(fontSize: 14.sp, color: AppColors.success, fontWeight: FontWeight.w600)),
            ],
          ),
          Slider(
            value: _reviewLimit.toDouble(),
            min: 0,
            max: 500,
            divisions: 100,
            label: '$_reviewLimit',
            activeColor: AppColors.success,
            onChanged: (v) => setState(() => _reviewLimit = v.round()),
          ),
          SizedBox(height: 2.h),
          Text('队列顺序', style: TextStyle(fontSize: 13.sp)),
          SizedBox(height: 8.h),
          Row(
            children: [
              Expanded(
                child: _modeChip('复习优先', StudyMode.reviewFirst),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: _modeChip('新词优先', StudyMode.newFirst),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _saving ? null : _saveSetting,
              icon: _saving
                  ? SizedBox(width: 14.w, height: 14.w, child: const CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save_outlined, size: 18),
              label: const Text('保存设置'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeChip(String label, int value) {
    final active = _mode == value;
    return GestureDetector(
      onTap: () => setState(() => _mode = value),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 11.h),
        decoration: BoxDecoration(
          color: active ? AppColors.primary.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: active ? AppColors.primary : AppTheme.subText(context).withOpacity(0.3),
            width: active ? 1.4 : 1,
          ),
        ),
        child: Center(
          child: Text(label,
              style: TextStyle(
                fontSize: 13.sp,
                color: active ? AppColors.primary : AppTheme.subText(context),
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              )),
        ),
      ),
    );
  }

  Widget _searchCard(Color sub) {
    final list = _filtered.take(60).toList();
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('词本内搜索', style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
          SizedBox(height: 10.h),
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: '输入单词或释义',
              prefixIcon: const Icon(Icons.search, size: 20),
              filled: true,
              fillColor: Theme.of(context).scaffoldBackgroundColor,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r), borderSide: BorderSide.none),
            ),
            onChanged: (v) => setState(() => _keyword = v.trim()),
          ),
          SizedBox(height: 8.h),
          if (list.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 16.h),
              child: Center(child: Text('没有匹配的单词', style: TextStyle(fontSize: 12.sp, color: sub))),
            )
          else
            ...list.map((w) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(w.word, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${w.phonetic}  ${w.meaning}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.sp, color: sub),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.volume_up_outlined, size: 19),
                    onPressed: () => AudioService.playWord(w.word),
                  ),
                  onTap: () => _showWordSheet(w),
                )),
        ],
      ),
    );
  }

  void _showWordSheet(Word w) {
    final record = LocalStore.record(w.id);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(22.w, 0, 22.w, 26.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(w.word, style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  icon: const Icon(Icons.volume_up),
                  onPressed: () => AudioService.playWord(w.word),
                ),
              ],
            ),
            Text(w.phonetic, style: TextStyle(fontSize: 13.sp, color: AppTheme.subText(context))),
            SizedBox(height: 12.h),
            Text(w.meaning, style: TextStyle(fontSize: 15.sp)),
            if (w.sentence.isNotEmpty) ...[
              SizedBox(height: 12.h),
              Text(w.sentence, style: TextStyle(fontSize: 13.sp, height: 1.5)),
              SizedBox(height: 4.h),
              Text(w.sentenceCn,
                  style: TextStyle(fontSize: 12.sp, color: AppTheme.subText(context), height: 1.5)),
            ],
            SizedBox(height: 16.h),
            _recordLine(record),
            SizedBox(height: 14.h),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await StudyService.addToReviewQueue(w.bookId, w.id);
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('已加入今日复习队列')));
                    },
                    icon: const Icon(Icons.replay, size: 18),
                    label: const Text('加入复习'),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await StudyService.markMastered(w.bookId, w.id, true);
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('已标记为熟词')));
                    },
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('标记熟词'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _recordLine(StudyRecord? r) {
    final sub = AppTheme.subText(context);
    if (r == null) {
      return Text('还没有学习记录', style: TextStyle(fontSize: 12.sp, color: sub));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('记忆阶段 ${r.stage} / ${kReviewNodes.length}　累计复习 ${r.reviewCount} 次',
            style: TextStyle(fontSize: 12.sp, color: sub)),
        SizedBox(height: 4.h),
        Text('下次复习：${r.nextReviewDate ?? '-'}${r.isMastered ? '（已掌握）' : ''}',
            style: TextStyle(fontSize: 12.sp, color: sub)),
      ],
    );
  }
}
