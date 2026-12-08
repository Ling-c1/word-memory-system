import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import 'count_target_dialog.dart';

/// 【今日新学目标弹窗】
/// ------------------------------------------------------------------
/// 首页「今日进度」卡里点新学行的「设置」按钮弹出，只负责保存目标，
/// 不会像 Review 那样直接把用户拉进学习页。
///   ① 今日计划新学词数：0~500，默认回显今天 / 上次填过的值
///   ② 今日已学新词：只读
/// 目标含义：今天最多从这个词库里学多少**新词**；填 0 表示今天只复习不学新词。
/// ------------------------------------------------------------------
Future<int?> showNewTargetDialog(
  BuildContext context, {
  required int available,
  required int doneToday,
  required int initialTarget,
}) {
  return showCountTargetDialog(
    context,
    title: '今日新学目标',
    icon: Icons.school_outlined,
    color: AppColors.success,
    fieldLabel: '今日计划新学词数',
    doneLabel: '今日已学新词',
    doneToday: doneToday,
    initialTarget: initialTarget,
    confirmLabel: '保存',
    emptyError: '请输入今天的新词数量',
    dynamicHint: (value) {
      if (value <= 0) return null;
      if (available <= 0) return '词库里的词都学过了，可以去「词库」导入新词本';
      if (value >= available) return '词库里只剩 $available 个没学过的词，今天能学完';
      return '词库里还剩 $available 个没学过的词，今天学 $value 个';
    },
    zeroHint: '填 0 表示今天不学新词，只复习到期的词',
    footerHint: available <= 0 ? '词库里没有未学过的词了' : null,
  );
}
