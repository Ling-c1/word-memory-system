import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import 'count_target_dialog.dart';

/// 【复习任务弹窗】
/// ------------------------------------------------------------------
/// 首页点 Review 卡片后弹出，让用户决定「今天只复习多少个」：
///   ① 今日计划复习词数：输入框，0~500，实时校验
///   ② 今日已复习完成：只读
/// 点「开始复习」返回用户填的数量；点「取消」或遮罩返回 null。
/// 数量超出今日到期总数时给提示：多出来的会顺延到明天。
///
/// 布局与校验都在通用弹窗 widgets/count_target_dialog.dart 里，
/// 这里只负责复习场景的文案与配色。
/// ------------------------------------------------------------------
Future<int?> showReviewTargetDialog(
  BuildContext context, {
  required int dueTotal,
  required int doneToday,
  required int initialTarget,

  /// 首页进度卡里只是「改目标」，按钮文案换成保存；从 Review 卡片进来才是开始复习
  String confirmLabel = '开始复习',
}) {
  return showCountTargetDialog(
    context,
    title: '今日复习任务',
    icon: Icons.event_repeat,
    color: AppColors.warning,
    fieldLabel: '今日计划复习词数',
    doneLabel: '今日已复习完成',
    doneToday: doneToday,
    initialTarget: initialTarget,
    confirmLabel: confirmLabel,
    emptyError: '请输入今天的复习数量',
    dynamicHint: (value) {
      final postponed = (dueTotal - value).clamp(0, 99999);
      if (postponed <= 0) return null;
      return '今日到期 $dueTotal 个，剩下 $postponed 个会顺延到明天继续复习';
    },
    zeroHint: '填 0 表示今天不复习，全部顺延到明天',
    footerHint: dueTotal == 0 ? '今天没有到期的复习单词，可以先学新词' : null,
  );
}
