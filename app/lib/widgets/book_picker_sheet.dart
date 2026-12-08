import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../db/local_store.dart';
import '../models/word_book.dart';

/**
 * 【首页 Learn · 先选词本】
 * ------------------------------------------------------------------
 * 点首页 Learn 卡片不再直接进跨词本队列，而是先弹这个深色磨砂选择面板，
 * 让用户明确「这次背哪一本」，避免多本单词混在一起。
 * 每本书后面显示「今日待学新词数」：min(每日新词上限, 该书未学词数)，
 * 数字为 0 的书置灰不可点。
 * ------------------------------------------------------------------
 */
Future<int?> showBookPicker(
  BuildContext context, {
  String title = '选择词本',
  String subtitle = '先选一个词本，再开始今天的背诵',
}) {
  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    barrierColor: Colors.black.withOpacity(0.45),
    builder: (_) => _BookPickerSheet(title: title, subtitle: subtitle),
  );
}

class _BookPickerSheet extends StatelessWidget {
  final String title;
  final String subtitle;

  const _BookPickerSheet({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final books = LocalStore.books();
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.72),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1C2230), Color(0xFF10131C)],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(26.r)),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 10.h),
            Center(
              child: Container(
                width: 38.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 4.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12.sp, color: Colors.white.withOpacity(0.45)),
                  ),
                ],
              ),
            ),
            SizedBox(height: 8.h),
            Flexible(
              child: books.isEmpty
                  ? Padding(
                      padding: EdgeInsets.symmetric(vertical: 40.h),
                      child: Center(
                        child: Text(
                          '还没有词本，先去导入一本吧',
                          style: TextStyle(fontSize: 13.sp, color: Colors.white.withOpacity(0.45)),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(14.w, 4.h, 14.w, 18.h),
                      shrinkWrap: true,
                      itemCount: books.length,
                      separatorBuilder: (_, __) => SizedBox(height: 8.h),
                      itemBuilder: (_, i) => _bookTile(context, books[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bookTile(BuildContext context, WordBook book) {
    final count = _todayNewCount(book);
    final enabled = count > 0;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16.r),
          onTap: enabled ? () => Navigator.pop(context, book.id) : null,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: Row(
              children: [
                Container(
                  width: 38.w,
                  height: 38.w,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: book.isOfficial
                          ? [AppColors.primary, AppColors.primaryDark]
                          : [AppColors.success, const Color(0xFF7BD3C8)],
                    ),
                    borderRadius: BorderRadius.circular(11.r),
                  ),
                  child: Icon(
                    book.isOfficial ? Icons.workspace_premium : Icons.folder_open,
                    color: Colors.white,
                    size: 19.w,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '共 ${book.wordCount} 词 · 已学 ${book.learnedCount}',
                        style: TextStyle(
                            fontSize: 11.sp, color: Colors.white.withOpacity(0.42)),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                  decoration: BoxDecoration(
                    color: (enabled ? const Color(0xFFFF9F45) : Colors.white)
                        .withOpacity(enabled ? 0.16 : 0.06),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    enabled ? '今日 $count 词' : '已学完',
                    style: TextStyle(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      color: enabled
                          ? const Color(0xFFFFB169)
                          : Colors.white.withOpacity(0.4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 该词本今天还能学多少新词：min(每日新词上限, 未学词数)
  int _todayNewCount(WordBook book) {
    final setting = LocalStore.setting(book.id);
    final learned = LocalStore.recordsOfBook(book.id).map((r) => r.wordId).toSet();
    final words = LocalStore.wordsOfBook(book.id);
    // 词还没缓存到本地时，退回服务端统计的已学数
    final int left = words.isEmpty
        ? (book.wordCount - book.learnedCount).clamp(0, book.wordCount).toInt()
        : words.where((w) => !learned.contains(w.id)).length;
    return left < setting.dailyNewLimit ? left : setting.dailyNewLimit;
  }
}
