import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';

/// 【拼写练习入口卡片】
/// ------------------------------------------------------------------
/// 放在底部导航「生词本」页里，但**独立于生词本**：
/// 拼的是「已复习过的词汇」（全词本 reviewCount ≥ 2 的记录），
/// 和星标收藏的生词没有关系，也不写任何学习记录。
///
/// 视觉：偏蓝的深玻璃，一眼和上方橙色的生词本统计卡区分开；
/// 与底部毛玻璃导航同一套语言（大圆角 + 1px 描边 + 真实高斯模糊）。
/// ------------------------------------------------------------------
class SpellingEntryCard extends StatelessWidget {
  /// 可拼写的已复习词汇数量
  final int count;

  /// 点击「开始拼写」
  final VoidCallback onTap;

  const SpellingEntryCard({
    super.key,
    required this.count,
    required this.onTap,
  });

  static const _accent = Color(0xFF5B8CFF);

  @override
  Widget build(BuildContext context) {
    final enabled = count > 0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24.r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          key: const ValueKey('spelling-entry'),
          padding: EdgeInsets.fromLTRB(18.w, 15.h, 18.w, 15.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24.r),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xF21A2A4A), Color(0xF20C1424)],
            ),
            border: Border.all(color: _accent.withOpacity(0.26)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34.w,
                    height: 34.w,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11.r),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF6E9BFF), AppColors.primary],
                      ),
                    ),
                    child: Icon(Icons.keyboard_alt_rounded,
                        size: 19.w, color: Colors.white),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('拼写练习',
                            style: TextStyle(
                                fontSize: 14.5.sp,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: 0.2)),
                        SizedBox(height: 3.h),
                        Text('拼写已复习过的词汇 · 独立于生词本',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 10.sp,
                                color: Colors.white.withOpacity(0.5))),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: _accent.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(color: _accent.withOpacity(0.3)),
                    ),
                    child: Text('$count 词',
                        style: TextStyle(
                            fontSize: 10.5.sp,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF9EB8FF))),
                  ),
                ],
              ),
              SizedBox(height: 11.h),
              Text(
                '看中文拼英文，拼错立刻给出正确拼写；只做输出练习，不写入学习记录，也不影响艾宾浩斯排期。',
                style: TextStyle(
                    fontSize: 10.5.sp,
                    height: 1.55,
                    color: Colors.white.withOpacity(0.38)),
              ),
              SizedBox(height: 12.h),
              SizedBox(
                width: double.infinity,
                height: 44.h,
                child: ElevatedButton.icon(
                  onPressed: enabled ? onTap : null,
                  icon: const Icon(Icons.keyboard_alt_outlined, size: 19),
                  label: Text(enabled ? '开始拼写（$count 个）' : '复习几个词后可以来拼写',
                      style: TextStyle(
                          fontSize: 14.sp, fontWeight: FontWeight.w600)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.white.withOpacity(0.08),
                    disabledForegroundColor: Colors.white.withOpacity(0.35),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
