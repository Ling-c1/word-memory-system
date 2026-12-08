import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';

/// 【每日数量目标弹窗 · 通用版】
/// ------------------------------------------------------------------
/// 首页有三处要填「今天做多少个」：
///   ① 点 Review 卡片 → 今日复习任务（填完直接开始复习）
///   ② 进度卡的新学行 → 今日新学目标（只保存，不进学习页）
///   ③ 进度卡的复习行 → 修改复习目标（只保存）
/// 三处除了标题、颜色、按钮文案不同，交互完全一样，所以抽成一个弹窗：
///   · 输入框只收 0~[max] 的整数，实时校验；
///   · 下方动态提示（比如「还有 N 个会顺延到明天」）；
///   · 点确认返回数字，点取消 / 遮罩返回 null。
/// ------------------------------------------------------------------
Future<int?> showCountTargetDialog(
  BuildContext context, {
  required String title,
  required IconData icon,
  required Color color,
  required String fieldLabel,
  required String doneLabel,
  required int doneToday,
  required int initialTarget,
  required String confirmLabel,
  String emptyError = '请输入数量',
  int max = 500,
  String? Function(int value)? dynamicHint,
  String? zeroHint,
  String? footerHint,
}) {
  return showDialog<int>(
    context: context,
    barrierDismissible: true, // 点遮罩关闭
    barrierColor: Colors.black.withOpacity(0.45),
    builder: (_) => _CountTargetDialog(
      title: title,
      icon: icon,
      color: color,
      fieldLabel: fieldLabel,
      doneLabel: doneLabel,
      doneToday: doneToday,
      initialTarget: initialTarget,
      confirmLabel: confirmLabel,
      emptyError: emptyError,
      max: max,
      dynamicHint: dynamicHint,
      zeroHint: zeroHint,
      footerHint: footerHint,
    ),
  );
}

class _CountTargetDialog extends StatefulWidget {
  final String title;
  final IconData icon;
  final Color color;
  final String fieldLabel;
  final String doneLabel;
  final int doneToday;
  final int initialTarget;
  final String confirmLabel;
  final String emptyError;
  final int max;
  final String? Function(int value)? dynamicHint;
  final String? zeroHint;
  final String? footerHint;

  const _CountTargetDialog({
    required this.title,
    required this.icon,
    required this.color,
    required this.fieldLabel,
    required this.doneLabel,
    required this.doneToday,
    required this.initialTarget,
    required this.confirmLabel,
    required this.emptyError,
    required this.max,
    this.dynamicHint,
    this.zeroHint,
    this.footerHint,
  });

  @override
  State<_CountTargetDialog> createState() => _CountTargetDialogState();
}

class _CountTargetDialogState extends State<_CountTargetDialog> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final init = widget.initialTarget.clamp(0, widget.max);
    _ctrl = TextEditingController(text: init.toString());
    _ctrl.addListener(_validate);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  int get _value => int.tryParse(_ctrl.text.trim()) ?? -1;

  bool get _valid =>
      _error == null && _ctrl.text.trim().isNotEmpty && _value >= 0;

  /// 实时校验：只允许 0~max 的整数
  void _validate() {
    final text = _ctrl.text.trim();
    String? err;
    if (text.isEmpty) {
      err = widget.emptyError;
    } else {
      final v = int.tryParse(text);
      if (v == null) {
        err = '只能输入数字';
      } else if (v < 0) {
        err = '不能小于 0';
      } else if (v > widget.max) {
        err = '单日最多 ${widget.max} 个';
      }
    }
    // 注意：必须无条件 setState —— 否则校验结论没变、但数字变了时，
    // 下面"剩下 N 个会顺延"的提示会停在旧数字上
    setState(() => _error = err);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final value = _value;
    final valid = _valid;
    final hint =
        _error == null && valid ? widget.dynamicHint?.call(value) : null;

    return Dialog(
      backgroundColor: dark ? AppColors.darkCard : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22.r)),
      insetPadding: EdgeInsets.symmetric(horizontal: 28.w),
      child: Padding(
        padding: EdgeInsets.fromLTRB(22.w, 22.h, 22.w, 14.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题
            Row(
              children: [
                Container(
                  width: 34.w,
                  height: 34.w,
                  decoration: BoxDecoration(
                    color: widget.color.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(widget.icon, size: 19.w, color: widget.color),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(widget.title,
                      style: TextStyle(
                          fontSize: 17.sp, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            SizedBox(height: 18.h),

            // ① 数量输入（可编辑）
            Text(widget.fieldLabel,
                style: TextStyle(
                    fontSize: 13.sp, color: AppTheme.subText(context))),
            SizedBox(height: 8.h),
            TextField(
              controller: _ctrl,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              autofocus: false,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3), // 最多 3 位，天然挡住 4 位数
              ],
              style: TextStyle(
                fontSize: 26.sp,
                fontWeight: FontWeight.w800,
                color: _error == null ? widget.color : AppColors.danger,
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor:
                    dark ? Colors.white.withOpacity(0.05) : AppColors.lightBg,
                contentPadding: EdgeInsets.symmetric(vertical: 12.h),
                suffixText: '个',
                suffixStyle: TextStyle(
                    fontSize: 13.sp, color: AppTheme.subText(context)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14.r),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14.r),
                  borderSide: BorderSide(
                    color: _error == null
                        ? (dark ? Colors.white12 : Colors.black12)
                        : AppColors.danger.withOpacity(0.6),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14.r),
                  borderSide: BorderSide(
                    color: _error == null ? widget.color : AppColors.danger,
                    width: 1.4,
                  ),
                ),
                errorText: _error,
                errorStyle: TextStyle(fontSize: 11.sp),
              ),
            ),

            // 动态提示（比如顺延、还剩多少可学）
            if (hint != null) ...[
              SizedBox(height: 8.h),
              Text(
                hint,
                style: TextStyle(
                    fontSize: 11.sp,
                    color: AppTheme.subText(context),
                    height: 1.5),
              ),
            ],
            if (_error == null &&
                valid &&
                value == 0 &&
                widget.zeroHint != null) ...[
              SizedBox(height: 8.h),
              Text(
                widget.zeroHint!,
                style: TextStyle(fontSize: 11.sp, color: widget.color),
              ),
            ],

            SizedBox(height: 16.h),
            Divider(
                height: 1,
                color: dark ? Colors.white12 : Colors.black.withOpacity(0.06)),
            SizedBox(height: 14.h),

            // ② 今日已完成（只读）
            Row(
              children: [
                Text(widget.doneLabel,
                    style: TextStyle(
                        fontSize: 13.sp, color: AppTheme.subText(context))),
                const Spacer(),
                Text('${widget.doneToday}',
                    style: TextStyle(
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.success,
                    )),
                SizedBox(width: 4.w),
                Text('个',
                    style: TextStyle(
                        fontSize: 12.sp, color: AppTheme.subText(context))),
              ],
            ),
            if (widget.footerHint != null) ...[
              SizedBox(height: 8.h),
              Text(widget.footerHint!,
                  style: TextStyle(fontSize: 11.sp, color: AppColors.success)),
            ],

            SizedBox(height: 20.h),
            // 底部按钮
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46.h,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                            color: dark ? Colors.white24 : Colors.black12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13.r)),
                        foregroundColor:
                            dark ? Colors.white70 : AppColors.lightText,
                      ),
                      child: Text('取消', style: TextStyle(fontSize: 14.sp)),
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 46.h,
                    child: ElevatedButton(
                      onPressed:
                          valid ? () => Navigator.pop(context, value) : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.color,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13.r)),
                      ),
                      child: Text(widget.confirmLabel,
                          style: TextStyle(
                              fontSize: 15.sp, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
