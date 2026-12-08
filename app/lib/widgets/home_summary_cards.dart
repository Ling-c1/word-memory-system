import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../pages/study_page.dart';
import '../services/study_service.dart';
import '../widgets/book_picker_sheet.dart';
import '../widgets/review_target_dialog.dart';

/// 【首页毛玻璃卡片】
/// ------------------------------------------------------------------
/// 首页顶部并排两张磨砂玻璃卡片：
///   左 Learn  → 今日待学新词数量，点击直接进入新词背诵页
///   右 Review → 今日到期待复习总数，点击先弹「今日复习任务」弹窗
/// 视觉规范：
///   · BackdropFilter 真实模糊 + 半透明渐变，大圆角
///   · 橙色高亮数字、白色粗体英文标题
///   · 深色模式用透明白，浅色模式用深色烟灰玻璃（保证白字依然清晰）
///   · 按下轻微缩放，松手回弹
/// 数据全部来自本地缓存，背完回到首页会自动刷新。
/// ------------------------------------------------------------------
class HomeSummaryCards extends StatefulWidget {
  const HomeSummaryCards({super.key, this.onFinished, this.initialSummary});

  /// 一次学习结束后回调，交给外层刷新词本列表
  final VoidCallback? onFinished;

  /// 仅用于组件测试：直接指定数字，跳过本地缓存（本地缓存需要 Hive 环境）
  final HomeSummary? initialSummary;

  @override
  State<HomeSummaryCards> createState() => HomeSummaryCardsState();
}

class HomeSummaryCardsState extends State<HomeSummaryCards> {
  late HomeSummary _summary =
      widget.initialSummary ?? StudyService.homeSummary();

  @override
  void initState() {
    super.initState();
    if (widget.initialSummary == null) _refresh();
  }

  /// 供外层（下拉刷新 / 从其他页面返回）主动刷新
  Future<void> refresh() => _refresh();

  Future<void> _refresh() async {
    if (!mounted || widget.initialSummary != null) return;
    setState(() => _summary = StudyService.homeSummary());
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Learn：先选词本，再进入该词本的新词背诵
  Future<void> _openLearn() async {
    // 首次点击时把词本单词补齐到本地（离线则用已有缓存）
    await StudyService.ensureWordsForAll();
    if (!mounted) return;
    // 【今日新学目标】今天还剩多少个新词名额（没设目标时为 null，按各词本上限走）
    final s = StudyService.homeSummary();
    final hasTarget = s.newTargetToday > 0;
    final remaining = s.learnRemaining;
    if (hasTarget && remaining <= 0) {
      _toast('今天的新学目标已完成，想多学几个可以在首页「新学」里改目标');
      return;
    }
    // 【首页 Learn · 先选词本】不再直接进跨词本队列
    final bookId = await showBookPicker(
      context,
      title: '选择词本',
      subtitle: '先选一个词本，再开始今天的新词背诵',
    );
    if (bookId == null || !mounted) return;

    final limit = hasTarget ? remaining : null;
    final q = StudyService.buildNewQueue(bookId: bookId, limit: limit);
    if (q.words.isEmpty) {
      _toast('这个词本今天没有待学新词了，换一本试试');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            StudyPage(bookId: bookId, newOnly: true, newLimit: limit),
      ),
    );
    await _refresh();
    widget.onFinished?.call();
  }

  /// Review：先弹窗设置今日计划复习词数，再进入复习
  Future<void> _openReview() async {
    final s = StudyService.homeSummary();
    final target = await showReviewTargetDialog(
      context,
      dueTotal: s.reviewCount,
      doneToday: s.reviewDoneToday,
      initialTarget: StudyService.initialReviewTarget(s.reviewCount),
    );
    if (target == null || !mounted) return; // 取消 / 点遮罩

    // 目标先落本地并同步后端（后台能看到"当日复习目标"）
    await StudyService.saveReviewTarget(target);
    await _refresh();
    if (target == 0) {
      _toast('今天不复习，到期的单词会顺延到明天');
      return;
    }

    final q = StudyService.buildReviewQueue(target);
    if (q.words.isEmpty) {
      _toast('没有可以复习的单词');
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudyPage(
          reviewOnly: true,
          reviewLimit: target,
          postponedCount: q.postponedCount,
        ),
      ),
    );
    await _refresh();
    widget.onFinished?.call();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // 高度按卡片宽度等比计算（约 0.74），避免用 .h 固定高度时
    // 在屏幕较矮的设备上把内部文字挤爆（会触发 RenderFlex 溢出）
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 14.w) / 2;
        final cardHeight = (cardWidth * 0.74).clamp(96.0, 170.0);
        return SizedBox(
          height: cardHeight,
          child: Stack(
            children: [
              // 玻璃后面放两团彩色光晕，模糊效果才看得出来
              Positioned(
                left: -18.w,
                top: -26.h,
                child: _glow(AppColors.warning, dark),
              ),
              Positioned(
                right: -22.w,
                bottom: -34.h,
                child: _glow(AppColors.primary, dark),
              ),
              Row(
                children: [
                  Expanded(
                    child: _GlassCard(
                      dark: dark,
                      title: 'Learn',
                      // 【今日进度拆分】设了新学目标后，卡片显示「目标还剩多少」
                      caption: _summary.newTargetToday > 0
                          ? '今日目标 ${_summary.newTargetToday} · 已学 ${_summary.newDoneToday}'
                          : '今日待学新词',
                      value: _summary.learnRemaining,
                      icon: Icons.school_outlined,
                      onTap: _openLearn,
                    ),
                  ),
                  SizedBox(width: 14.w),
                  Expanded(
                    child: _GlassCard(
                      dark: dark,
                      title: 'Review',
                      caption: _summary.reviewDoneToday > 0
                          ? '今日已复习 ${_summary.reviewDoneToday}'
                          : '今日到期待复习',
                      value: _summary.reviewCount,
                      icon: Icons.replay_circle_filled_outlined,
                      onTap: _openReview,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _glow(Color color, bool dark) {
    return Container(
      width: 150.w,
      height: 150.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withOpacity(dark ? 0.5 : 0.42), color.withOpacity(0)],
        ),
      ),
    );
  }
}

/// 单张毛玻璃卡片（内部处理点击缩放动效）
class _GlassCard extends StatefulWidget {
  final bool dark;
  final String title;
  final String caption;
  final int value;
  final IconData icon;
  final VoidCallback onTap;

  const _GlassCard({
    required this.dark,
    required this.title,
    required this.caption,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  @override
  State<_GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<_GlassCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    // 浅色模式改用深色烟灰玻璃，保证白色标题依然清晰（和深色模式是同一套观感）
    final gradientColors = dark
        ? [Colors.white.withOpacity(0.16), Colors.white.withOpacity(0.05)]
        : [
            const Color(0xFF3B4763).withOpacity(0.72),
            const Color(0xFF232B3D).withOpacity(0.62)
          ];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26.r),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26.r),
                gradient: LinearGradient(
                  colors: gradientColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: Colors.white.withOpacity(dark ? 0.18 : 0.35),
                  width: 1,
                ),
                boxShadow: dark
                    ? null
                    : [
                        BoxShadow(
                          color: const Color(0xFF1B2233).withOpacity(0.22),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const Spacer(),
                      Icon(widget.icon,
                          size: 16.w, color: Colors.white.withOpacity(0.55)),
                    ],
                  ),
                  const Spacer(),
                  // 橙色高亮数字
                  Text(
                    '${widget.value}',
                    style: TextStyle(
                      fontSize: 40.sp,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFFFF9F45),
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    widget.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Colors.white.withOpacity(0.62),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
