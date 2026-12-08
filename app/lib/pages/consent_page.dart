import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../core/legal_text.dart';
import '../db/local_store.dart';
import 'home_page.dart';
import 'legal_doc_page.dart';
import 'login_page.dart';

/// 首次启动的隐私授权页
///
/// 上架合规要求：App 首次运行必须以显著方式告知收集哪些个人信息、用于什么目的，
/// 并由用户主动点击同意后才可进入应用；不得默认勾选、不得以"继续使用即同意"代替明示同意。
class ConsentPage extends StatefulWidget {
  const ConsentPage({super.key});

  @override
  State<ConsentPage> createState() => _ConsentPageState();
}

class _ConsentPageState extends State<ConsentPage> {
  bool _busy = false;

  Future<void> _agree() async {
    if (_busy) return;
    setState(() => _busy = true);
    // 记录同意时间与政策版本，便于日后审计
    await LocalStore.setConsent(LegalText.privacyVersion);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LocalStore.isLogin ? const HomePage() : const LoginPage(),
      ),
    );
  }

  void _disagree() {
    // 不同意则不进入应用，直接退出进程
    SystemNavigator.pop();
  }

  void _openDoc(String title, String content) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LegalDocPage(title: title, content: content)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textColor = dark ? AppColors.darkText : AppColors.lightText;
    final sub = AppTheme.subText(context);
    final card = dark ? AppColors.darkCard : AppColors.lightCard;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(22.w, 18.h, 22.w, 18.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 2),
              // 与桌面图标一致的渐变标识
              Center(
                child: Container(
                  width: 84.w,
                  height: 84.w,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22.r),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF5582FF), Color(0xFF17266E)],
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text('词',
                      style: TextStyle(
                          fontSize: 42.sp,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          height: 1.1)),
                ),
              ),
              SizedBox(height: 22.h),
              Text('欢迎使用单词记忆',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.w700, color: textColor)),
              SizedBox(height: 8.h),
              Text('开始前，请阅读并同意以下条款',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.sp, color: sub)),
              SizedBox(height: 26.h),

              // 条款入口 + 收集说明
              Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Column(
                  children: [
                    _docRow('《用户协议》', () => _openDoc('用户协议', LegalText.agreement), sub),
                    Divider(height: 1, color: dark ? Colors.white10 : const Color(0xFFEDF0F6)),
                    _docRow('《隐私政策》', () => _openDoc('隐私政策', LegalText.privacy), sub),
                  ],
                ),
              ),
              SizedBox(height: 16.h),
              Container(
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: dark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF0F3FA),
                  borderRadius: BorderRadius.circular(14.r),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _bullet('我们仅收集手机号、昵称与你的学习记录，用于账号登录与多设备同步', sub),
                    _bullet('不收集位置、通讯录、短信、相册，不含任何广告或行为分析 SDK', sub),
                    _bullet('词本与学习进度会同时保存在本机，断网也能正常背词', sub),
                    _bullet('你可以随时在「我的」中导出数据、重置记录或注销账号', sub),
                  ],
                ),
              ),

              const Spacer(flex: 3),
              SizedBox(
                height: 50.h,
                child: FilledButton(
                  onPressed: _busy ? null : _agree,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text('同意并继续',
                          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600)),
                ),
              ),
              SizedBox(height: 6.h),
              TextButton(
                onPressed: _busy ? null : _disagree,
                child: Text('不同意，退出应用', style: TextStyle(fontSize: 13.sp, color: sub)),
              ),
              SizedBox(height: 4.h),
              Text(
                '点击"同意并继续"即表示你已阅读并同意上述条款（版本 ${LegalText.privacyVersion}）',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5.sp, color: sub, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _docRow(String label, VoidCallback onTap, Color sub) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 13.h),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: TextStyle(fontSize: 14.5.sp, color: AppColors.primary, fontWeight: FontWeight.w500)),
            ),
            Icon(Icons.chevron_right, size: 20.sp, color: sub),
          ],
        ),
      ),
    );
  }

  Widget _bullet(String text, Color sub) {
    return Padding(
      padding: EdgeInsets.only(bottom: 7.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 5.h, right: 7.w),
            child: Container(
              width: 4.5.w,
              height: 4.5.w,
              decoration: BoxDecoration(color: sub, shape: BoxShape.circle),
            ),
          ),
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 12.sp, color: sub, height: 1.55)),
          ),
        ],
      ),
    );
  }
}
