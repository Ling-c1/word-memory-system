import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../services/study_service.dart';

/// 【首页 · 今日进度卡（拆分版）】
/// ------------------------------------------------------------------
/// 原来只有一条进度条、分母混着复习目标，看不出「新学」和「复习」各自做到哪了。
/// 现在拆成两条独立进度：
///   新学（绿）：今日已学新词 / 今日新学目标（没设目标时按「已学 + 各词本上限」）
///   复习（蓝）：今日已复习 / 今日复习目标（没设目标时按「已复习 + 到期」）
/// 每条右侧都有「设目标 / 改目标」小胶囊，点了就弹对应的数量弹窗，
/// 由外层（HomeDashboardView）负责保存与刷新，卡片本身只负责展示与回调。
/// ------------------------------------------------------------------
class TodayProgressCard extends StatelessWidget {
  final HomeSummary summary;

  /// 点「新学」的目标胶囊
  final VoidCallback onEditNewTarget;

  /// 点「复习」的目标胶囊
  final VoidCallback onEditReviewTarget;

  const TodayProgressCard({
    super.key,
    required this.summary,
    required this.onEditNewTarget,
    required this.onEditReviewTarget,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sub = AppTheme.subText(context);

    return Container(
      key: const ValueKey('today-progress'),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 15.h),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(
          color: (dark ? Colors.white : Colors.black).withOpacity(0.06),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('今日进度',
                  style:
                      TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700)),
              SizedBox(width: 8.w),
              Expanded(
                child: Text('新学与复习分开统计，目标可随时调整',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5.sp, color: sub)),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          _block(
            context,
            dark: dark,
            label: '新学',
            icon: Icons.school_outlined,
            color: AppColors.success,
            done: summary.newDoneToday,
            denominator: summary.newTargetDenominator,
            progress: summary.newProgress,
            targetSet: summary.newTargetToday > 0,
            onEdit: onEditNewTarget,
          ),
          SizedBox(height: 13.h),
          _block(
            context,
            dark: dark,
            label: '复习',
            icon: Icons.replay_circle_filled_outlined,
            color: AppColors.primary,
            done: summary.reviewDoneToday,
            denominator: summary.reviewTargetDenominator,
            progress: summary.reviewProgress,
            targetSet: summary.targetToday > 0,
            onEdit: onEditReviewTarget,
          ),
          SizedBox(height: 11.h),
          Text(
            summary.isEmpty
                ? '今天没有待办，去词库挑一本词本开始吧'
                : (summary.reviewCount > 0
                    ? '还有 ${summary.reviewCount} 个到期词等着复习'
                    : '今天的到期词都复习完了'),
            style: TextStyle(fontSize: 11.5.sp, color: sub),
          ),
        ],
      ),
    );
  }

  /// 单条进度：图标 + 名称 + 「已完成 / 目标」+ 百分比 + 调目标入口 + 进度条
  Widget _block(
    BuildContext context, {
    required bool dark,
    required String label,
    required IconData icon,
    required Color color,
    required int done,
    required int denominator,
    required double progress,
    required bool targetSet,
    required VoidCallback onEdit,
  }) {
    final sub = AppTheme.subText(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14.w, color: color),
            SizedBox(width: 5.w),
            Text(label,
                style:
                    TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w700)),
            SizedBox(width: 7.w),
            Expanded(
              child: Text(
                denominator > 0 ? '$done / $denominator' : '$done',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12.sp, fontWeight: FontWeight.w600, color: sub),
              ),
            ),
            Text('${(progress * 100).round()}%',
                style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w800,
                    color: color)),
            SizedBox(width: 8.w),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onEdit,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.5.h),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(color: color.withOpacity(0.24)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.tune_rounded, size: 11.w, color: color),
                    SizedBox(width: 3.w),
                    Text(targetSet ? '改目标' : '设目标',
                        style: TextStyle(
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w600,
                            color: color)),
                  ],
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 7.h),
        ClipRRect(
          borderRadius: BorderRadius.circular(6.r),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7.h,
            backgroundColor:
                (dark ? Colors.white : Colors.black).withOpacity(0.07),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}
