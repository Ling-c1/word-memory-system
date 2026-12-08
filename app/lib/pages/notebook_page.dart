import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../models/notebook_word.dart';
import '../models/word.dart';
import '../services/notebook_service.dart';
import '../services/audio_service.dart';
import '../services/study_service.dart';
import '../widgets/spelling_entry_card.dart';
import 'spelling_page.dart';
import 'study_page.dart';

/// 【生词本模块】独立页面
/// ------------------------------------------------------------------
/// 与「每日复习池」完全独立：
///   · 背词时点卡片右上角星标，把难词收进这里；
///   · 生词不会自动出现在首页 Review 的到期池里，也不会改变艾宾浩斯排期；
///   · 只有点「开始生词复习」才手动发起，复用同一套 A/B 双阶段调度。
/// 视觉：深色磨砂卡片（浅色模式下也是深玻璃），与首页 Learn / Review 卡片同一套语言。
/// ------------------------------------------------------------------
class NotebookPage extends StatefulWidget {
  const NotebookPage({super.key});

  @override
  State<NotebookPage> createState() => NotebookPageState();
}

class NotebookPageState extends State<NotebookPage> {
  List<NotebookWord> _items = [];
  String _keyword = '';
  final _searchCtrl = TextEditingController();

  /// 【拼写练习】已复习过的词汇（独立于生词本，只用来拼写，不写学习记录）
  List<Word> _spellingWords = [];

  @override
  void initState() {
    super.initState();
    _items = NotebookService.all();
    _spellingWords = StudyService.reviewedWords();
    _refresh();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// 供外部（切换底部 Tab 时）刷新
  Future<void> refresh() => _refresh();

  Future<void> _refresh() async {
    // 先显示本地，联网后再用服务端数据覆盖（换设备能恢复）
    setState(() {
      _items = NotebookService.all();
      _spellingWords = StudyService.reviewedWords();
    });
    await NotebookService.refresh();
    if (!mounted) return;
    setState(() {
      _items = NotebookService.all();
      _spellingWords = StudyService.reviewedWords();
    });
  }

  List<NotebookWord> get _filtered {
    if (_keyword.isEmpty) return _items;
    final k = _keyword.toLowerCase();
    return _items
        .where((n) =>
            n.word.toLowerCase().contains(k) || n.meaning.contains(_keyword))
        .toList();
  }

  int get _reviewedCount => _items.where((n) => n.reviewCount > 0).length;

  Future<void> _startReview() async {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('生词本还是空的，先去背词时点星标收藏')));
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const StudyPage(notebookOnly: true)),
    );
    if (!mounted) return;
    _refresh();
  }

  /// 【拼写练习 · 已复习词汇】独立于生词本的第二个练习入口
  /// 数据源是「复习过的词」（reviewCount ≥ 2），不是生词本里的星标词；
  /// 只读本地快照，不写学习记录 → 不影响艾宾浩斯排期与每日复习池。
  Future<void> _startSpelling() async {
    if (_spellingWords.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('还没有复习过的单词，先完成几次复习再来拼写')),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SpellingPage(words: List<Word>.from(_spellingWords)),
      ),
    );
    if (!mounted) return;
    setState(() => _spellingWords = StudyService.reviewedWords());
  }

  Future<void> _remove(NotebookWord item) async {
    await NotebookService.remove(item.wordId);
    if (!mounted) return;
    setState(() => _items = NotebookService.all());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已移出生词本：${item.word}'),
        action: SnackBarAction(
          label: '撤销',
          onPressed: () async {
            await NotebookService.add(item.toWord());
            if (mounted) setState(() => _items = NotebookService.all());
          },
        ),
      ),
    );
  }

  void _showDetail(NotebookWord item) {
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
                  child: Text(item.word,
                      style: TextStyle(
                          fontSize: 24.sp, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  icon: const Icon(Icons.volume_up),
                  onPressed: () => AudioService.playWord(item.word),
                ),
              ],
            ),
            Text(item.phonetic,
                style: TextStyle(
                    fontSize: 13.sp, color: AppTheme.subText(context))),
            SizedBox(height: 12.h),
            Text(item.meaning, style: TextStyle(fontSize: 15.sp, height: 1.6)),
            if (item.sentence.isNotEmpty) ...[
              SizedBox(height: 12.h),
              Text(item.sentence,
                  style: TextStyle(fontSize: 13.sp, height: 1.5)),
              SizedBox(height: 4.h),
              Text(item.sentenceCn,
                  style: TextStyle(
                      fontSize: 12.sp,
                      height: 1.5,
                      color: AppTheme.subText(context))),
            ],
            SizedBox(height: 14.h),
            Text(
              '加入于 ${item.addedAt}　生词复习 ${item.reviewCount} 次'
              '${item.lastReviewDate == null ? '' : '　最近 ${item.lastReviewDate}'}',
              style:
                  TextStyle(fontSize: 12.sp, color: AppTheme.subText(context)),
            ),
            SizedBox(height: 16.h),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _remove(item);
                },
                icon: const Icon(Icons.star_border_rounded, size: 18),
                label: const Text('移出生词本'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: BorderSide(color: AppColors.danger.withOpacity(0.4)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return Stack(
      children: [
        // 深色玻璃背后放两团光晕，磨砂质感才看得出来
        Positioned(
          left: -60.w,
          top: -30.h,
          child: _glow(const Color(0xFFFF9F45), 0.30),
        ),
        Positioned(
          right: -70.w,
          top: 160.h,
          child: _glow(const Color(0xFF4C7CF3), 0.28),
        ),
        RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: EdgeInsets.fromLTRB(18.w, 8.h, 18.w, 118.h),
            children: [
              _headerCard(context),
              SizedBox(height: 12.h),
              // 【拼写练习】独立于生词本：拼的是「已复习过的词汇」
              SpellingEntryCard(
                count: _spellingWords.length,
                onTap: _startSpelling,
              ),
              SizedBox(height: 16.h),
              if (_items.isNotEmpty) ...[
                _searchBox(context),
                SizedBox(height: 12.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 2.w),
                  child: Row(
                    children: [
                      Text('全部生词',
                          style: TextStyle(
                              fontSize: 13.sp, fontWeight: FontWeight.w600)),
                      SizedBox(width: 6.w),
                      Text('${list.length}',
                          style: TextStyle(
                              fontSize: 12.sp,
                              color: AppTheme.subText(context))),
                    ],
                  ),
                ),
                SizedBox(height: 8.h),
              ],
              if (list.isEmpty)
                _emptyView(context)
              else
                ...list.map((n) => _wordTile(context, n)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _glow(Color color, double opacity) {
    return Container(
      width: 200.w,
      height: 200.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [
          color.withOpacity(opacity),
          color.withOpacity(0),
        ]),
      ),
    );
  }

  /// 顶部深色磨砂统计卡
  Widget _headerCard(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24.r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: EdgeInsets.fromLTRB(18.w, 16.h, 18.w, 16.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24.r),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xF21B2130), Color(0xF20E1119)],
            ),
            border: Border.all(color: Colors.white.withOpacity(0.10)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('生词本',
                      style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.3)),
                  SizedBox(width: 8.w),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Text('独立复习库',
                        style: TextStyle(
                            fontSize: 10.sp,
                            color: Colors.white.withOpacity(0.55))),
                  ),
                  const Spacer(),
                  Icon(Icons.star_rounded,
                      size: 18.w, color: const Color(0xFFFFB74D)),
                ],
              ),
              SizedBox(height: 10.h),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${_items.length}',
                      style: TextStyle(
                          fontSize: 40.sp,
                          height: 1.0,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFFF9F45))),
                  SizedBox(width: 6.w),
                  Padding(
                    padding: EdgeInsets.only(bottom: 5.h),
                    child: Text('个生词',
                        style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.white.withOpacity(0.55))),
                  ),
                  const Spacer(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('今日新增 ${NotebookService.todayAdded()}',
                          style: TextStyle(
                              fontSize: 11.sp,
                              color: Colors.white.withOpacity(0.6))),
                      SizedBox(height: 2.h),
                      Text('已复习过 $_reviewedCount',
                          style: TextStyle(
                              fontSize: 11.sp,
                              color: Colors.white.withOpacity(0.4))),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 14.h),
              SizedBox(
                width: double.infinity,
                height: 44.h,
                child: ElevatedButton.icon(
                  onPressed: _items.isEmpty ? null : _startReview,
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text('开始生词复习',
                      style: TextStyle(
                          fontSize: 14.sp, fontWeight: FontWeight.w600)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF9F45),
                    foregroundColor: const Color(0xFF1A1206),
                    disabledBackgroundColor: Colors.white.withOpacity(0.08),
                    disabledForegroundColor: Colors.white.withOpacity(0.35),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r)),
                  ),
                ),
              ),
              SizedBox(height: 8.h),
              Text('生词只在这里复习，不会进入每日复习池，也不影响艾宾浩斯排期',
                  style: TextStyle(
                      fontSize: 10.sp, color: Colors.white.withOpacity(0.32))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchBox(BuildContext context) {
    return TextField(
      controller: _searchCtrl,
      style: TextStyle(fontSize: 13.sp),
      decoration: InputDecoration(
        hintText: '搜索生词或释义',
        hintStyle: TextStyle(fontSize: 13.sp, color: AppTheme.subText(context)),
        prefixIcon: const Icon(Icons.search, size: 20),
        isDense: true,
        filled: true,
        fillColor: Theme.of(context).brightness == Brightness.dark
            ? AppColors.darkCard
            : Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.r),
          borderSide: BorderSide.none,
        ),
      ),
      onChanged: (v) => setState(() => _keyword = v.trim()),
    );
  }

  Widget _wordTile(BuildContext context, NotebookWord item) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // 卡片统一深玻璃，白字在任何主题下都清晰
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18.r),
          onTap: () => _showDetail(item),
          child: Container(
            padding: EdgeInsets.fromLTRB(15.w, 13.h, 8.w, 13.h),
            decoration: BoxDecoration(
              color: dark ? AppColors.darkCard : const Color(0xFF232A3A),
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(color: Colors.white.withOpacity(0.07)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              item.word,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          if (item.phonetic.trim().isNotEmpty)
                            Flexible(
                              child: Text(
                                item.phonetic,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11.sp,
                                    color: Colors.white.withOpacity(0.4)),
                              ),
                            ),
                        ],
                      ),
                      SizedBox(height: 5.h),
                      Text(
                        item.meaning,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12.5.sp,
                            height: 1.4,
                            color: Colors.white.withOpacity(0.72)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '移出生词本',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _remove(item),
                  icon: const Icon(Icons.star_rounded,
                      size: 22, color: Color(0xFFFFB74D)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyView(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 46.h),
      child: Column(
        children: [
          Icon(Icons.star_border_rounded,
              size: 54.w, color: AppTheme.subText(context).withOpacity(0.5)),
          SizedBox(height: 12.h),
          Text('生词本还是空的',
              style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600)),
          SizedBox(height: 6.h),
          Text('背词时点卡片右上角的星星，\n把总记不住的词收进来单独复习',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12.sp,
                  height: 1.6,
                  color: AppTheme.subText(context))),
        ],
      ),
    );
  }
}
