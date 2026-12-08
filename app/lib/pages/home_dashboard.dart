import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../db/local_store.dart';
import '../services/study_service.dart';
import '../widgets/home_summary_cards.dart';
import '../widgets/new_target_dialog.dart';
import '../widgets/review_target_dialog.dart';
import '../widgets/today_progress_card.dart';

/// 【首页】今日学习面板
/// ------------------------------------------------------------------
/// 底部导航第 1 个 Tab，只放“今天该干什么”：
///   · 问候语 + 日期
///   · Learn / Review 两张毛玻璃大卡（组件复用 HomeSummaryCards）
///   · 今日进度：拆成**新学**（绿）和**复习**（蓝）两条独立进度条，
///     每条都能点「设目标 / 改目标」随时调整今天的数量：
///       新学 → showNewTargetDialog（只保存，同时决定 Learn 队列长度）
///       复习 → showReviewTargetDialog（只保存，和 Review 卡片共用同一个目标）
/// 词本管理（官方词库、我的词本、导入）全部挪到「词库」Tab，
/// 首页不再承担书架职能，避免首屏过重。
/// ------------------------------------------------------------------
class HomeDashboardView extends StatefulWidget {
  const HomeDashboardView({super.key, this.onChanged});

  /// 学习结束或数据变化后，通知外层刷新词库 / 角标
  final VoidCallback? onChanged;

  @override
  State<HomeDashboardView> createState() => HomeDashboardState();
}

class HomeDashboardState extends State<HomeDashboardView> {
  final GlobalKey<HomeSummaryCardsState> _cardsKey =
      GlobalKey<HomeSummaryCardsState>();
  HomeSummary _summary = StudyService.homeSummary();

  @override
  void initState() {
    super.initState();
    refresh();
  }

  /// 供外层（切回首页 Tab / 下拉刷新）调用
  Future<void> refresh() async {
    if (!mounted) return;
    await _cardsKey.currentState?.refresh();
    if (!mounted) return;
    setState(() => _summary = StudyService.homeSummary());
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 6) return '夜深了';
    if (h < 12) return '早上好';
    if (h < 14) return '中午好';
    if (h < 18) return '下午好';
    return '晚上好';
  }

  String get _dateText {
    final now = DateTime.now();
    const week = ['一', '二', '三', '四', '五', '六', '日'];
    return '${now.month} 月 ${now.day} 日 · 周${week[now.weekday - 1]}';
  }

  /// 【今日进度拆分】两个目标弹窗
  /// 新学目标只保存，不进学习页；复习目标同样只保存（进学习页走 Learn/Review 卡片）
  Future<void> _editNewTarget() async {
    final s = _summary;
    final target = await showNewTargetDialog(
      context,
      available: s.newAvailable,
      doneToday: s.newDoneToday,
      initialTarget: StudyService.initialNewTarget(s.learnRemaining),
    );
    if (target == null || !mounted) return;
    await StudyService.saveNewTarget(target);
    if (!mounted) return;
    await refresh();
    widget.onChanged?.call();
    if (!mounted) return;
    _toast(target == 0 ? '今日不学新词，只复习到期的词' : '今日新学目标已设为 $target 个');
  }

  Future<void> _editReviewTarget() async {
    final s = _summary;
    final target = await showReviewTargetDialog(
      context,
      dueTotal: s.reviewCount,
      doneToday: s.reviewDoneToday,
      initialTarget: StudyService.initialReviewTarget(s.reviewCount),
      confirmLabel: '保存',
    );
    if (target == null || !mounted) return;
    await StudyService.saveReviewTarget(target);
    if (!mounted) return;
    await refresh();
    widget.onChanged?.call();
    if (!mounted) return;
    _toast(target == 0 ? '今天不复习，到期单词会顺延到明天' : '今日复习目标已设为 $target 个');
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(msg), duration: const Duration(milliseconds: 1400)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 110.h),
        children: [
          _greetingRow(),
          SizedBox(height: 18.h),
          // 【首页毛玻璃卡片】Learn / Review
          HomeSummaryCards(
            key: _cardsKey,
            onFinished: () {
              refresh();
              widget.onChanged?.call();
            },
          ),
          SizedBox(height: 18.h),
          // 【今日进度拆分】新学 / 复习两条独立进度，各自可调目标
          TodayProgressCard(
            summary: _summary,
            onEditNewTarget: _editNewTarget,
            onEditReviewTarget: _editReviewTarget,
          ),
        ],
      ),
    );
  }

  Widget _greetingRow() {
    final sub = AppTheme.subText(context);
    final name = LocalStore.nickname.trim();
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name.isEmpty ? _greeting : '$_greeting，$name',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 21.sp, fontWeight: FontWeight.w700, height: 1.2),
              ),
              SizedBox(height: 4.h),
              Text(_dateText, style: TextStyle(fontSize: 12.sp, color: sub)),
            ],
          ),
        ),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
          decoration: BoxDecoration(
            color: AppColors.warning.withOpacity(0.12),
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.local_fire_department_rounded,
                  size: 14.w, color: AppColors.warning),
              SizedBox(width: 3.w),
              Text('今日目标',
                  style: TextStyle(
                      fontSize: 11.sp,
                      color: AppColors.warning,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }
}
