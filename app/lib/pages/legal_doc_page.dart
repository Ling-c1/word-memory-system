import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';

/// 法律文本展示页（用户协议 / 隐私政策共用）
class LegalDocPage extends StatelessWidget {
  const LegalDocPage({super.key, required this.title, required this.content});

  final String title;
  final String content;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textColor = dark ? AppColors.darkText : AppColors.lightText;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(18.w, 12.h, 18.w, 32.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(
                content,
                style: TextStyle(fontSize: 13.5.sp, height: 1.75, color: textColor),
              ),
              SizedBox(height: 24.h),
              Center(
                child: Text(
                  '如对条款有疑问，可通过文中的联系方式与我们联系',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.sp, color: AppTheme.subText(context), height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
