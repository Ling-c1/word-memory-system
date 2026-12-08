import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/api_client.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../db/local_store.dart';
import '../services/study_service.dart';
import 'home_page.dart';

/// 登录 / 注册页：支持账号密码、手机号验证码两种方式
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _accountCtrl = TextEditingController(text: '');
  final _passwordCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();

  bool _byCode = false;
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _accountCtrl.dispose();
    _passwordCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final account = _accountCtrl.text.trim();
    if (!RegExp(r'^1[3-9]\d{9}$').hasMatch(account)) {
      _toast('请输入正确的手机号');
      return;
    }
    try {
      final data = await Api.post('/auth/sms-code', data: {'phone': account});
      _toast('验证码已发送（开发环境：${data['code']}）');
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _login() async {
    final account = _accountCtrl.text.trim();
    if (account.isEmpty) {
      _toast('请输入手机号 / 用户名');
      return;
    }
    if (!_byCode && _passwordCtrl.text.isEmpty) {
      _toast('请输入密码');
      return;
    }
    setState(() => _loading = true);
    try {
      final data = await Api.post('/auth/login', data: {
        'account': account,
        'password': _byCode ? null : _passwordCtrl.text,
        'code': _byCode ? _codeCtrl.text : null,
        'type': _byCode ? 'code' : 'password',
      });
      await LocalStore.saveLogin(Map<String, dynamic>.from(data as Map));
      // 登录后立刻拉取词本与设置，保证离线可用
      try {
        await SyncService.pullAll();
        await SyncService.pushPending(silent: true);
      } on ApiException {
        // 网络不稳时先用本地缓存
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final sub = AppTheme.subText(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 28.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: '服务器设置',
                  icon: const Icon(Icons.dns_outlined),
                  onPressed: _showServerSetting,
                ),
              ),
              SizedBox(height: 30.h),
              Container(
                width: 58.w,
                height: 58.w,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
                  borderRadius: BorderRadius.circular(18.r),
                ),
                child: Center(
                  child: Text('W', style: TextStyle(color: Colors.white, fontSize: 30.sp, fontWeight: FontWeight.w700)),
                ),
              ),
              SizedBox(height: 22.h),
              Text('欢迎回来', style: TextStyle(fontSize: 28.sp, fontWeight: FontWeight.w700)),
              SizedBox(height: 8.h),
              Text('每天一点，把单词真正记进脑子里', style: TextStyle(fontSize: 13.sp, color: sub)),
              SizedBox(height: 34.h),

              _buildField(
                controller: _accountCtrl,
                hint: '手机号 / 用户名',
                icon: Icons.person_outline,
                keyboardType: TextInputType.phone,
              ),
              SizedBox(height: 14.h),
              if (!_byCode)
                _buildField(
                  controller: _passwordCtrl,
                  hint: '登录密码',
                  icon: Icons.lock_outline,
                  obscure: _obscure,
                  suffix: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(child: _buildField(controller: _codeCtrl, hint: '验证码', icon: Icons.sms_outlined)),
                    SizedBox(width: 10.w),
                    SizedBox(
                      height: 54.h,
                      child: OutlinedButton(
                        onPressed: _sendCode,
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                        ),
                        child: Text('获取验证码', style: TextStyle(fontSize: 13.sp)),
                      ),
                    ),
                  ],
                ),

              SizedBox(height: 12.h),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _byCode = !_byCode),
                  child: Text(_byCode ? '使用密码登录' : '使用验证码登录', style: TextStyle(fontSize: 13.sp)),
                ),
              ),
              SizedBox(height: 10.h),
              SizedBox(
                height: 52.h,
                child: ElevatedButton(
                  onPressed: _loading ? null : _login,
                  child: _loading
                      ? SizedBox(
                          width: 20.w,
                          height: 20.w,
                          child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('登录'),
                ),
              ),
              SizedBox(height: 18.h),
              Center(
                child: TextButton(
                  onPressed: _showRegister,
                  child: Text('还没有账号？立即注册', style: TextStyle(fontSize: 13.sp, color: AppColors.primary)),
                ),
              ),
              SizedBox(height: 24.h),
              Center(
                child: Text(
                  '离线也能背单词 · 学习记录自动同步',
                  style: TextStyle(fontSize: 11.sp, color: sub),
                ),
              ),
              SizedBox(height: 20.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscure = false,
    Widget? suffix,
    TextInputType? keyboardType,
  }) {
    return SizedBox(
      height: 54.h,
      child: TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboardType,
        style: TextStyle(fontSize: 15.sp),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, size: 20),
          suffixIcon: suffix,
          filled: true,
          fillColor: Theme.of(context).cardColor,
          contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 15.h),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14.r),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  /// 运行期修改后端地址（真机调试很实用，免去重新打包）
  void _showServerSetting() {
    final ctrl = TextEditingController(text: ApiConfig.baseUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('服务器设置'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(hintText: 'http://192.168.1.10:8080/api'),
            ),
            SizedBox(height: 10.h),
            Text('模拟器访问本机：http://10.0.2.2:8080/api\n真机请填电脑局域网 IP',
                style: TextStyle(fontSize: 12.sp, color: AppTheme.subText(context))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () async {
              ApiConfig.setBaseUrl(ctrl.text);
              // 落库，避免每次启动都要重新填写服务器地址
              await LocalStore.setServerUrl(ApiConfig.baseUrl);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  /// 注册弹窗
  void _showRegister() {
    final phoneCtrl = TextEditingController();
    final pwdCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('注册账号'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: '手机号')),
            TextField(controller: pwdCtrl, obscureText: true, decoration: const InputDecoration(labelText: '密码（6~20 位）')),
            TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: '验证码（开发环境 123456）')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () async {
              try {
                final data = await Api.post('/auth/register', data: {
                  'phone': phoneCtrl.text.trim(),
                  'password': pwdCtrl.text,
                  'code': codeCtrl.text.trim(),
                });
                await LocalStore.saveLogin(Map<String, dynamic>.from(data as Map));
                try {
                  await SyncService.pullAll();
                } on ApiException {
                  // 忽略
                }
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const HomePage()),
                  (route) => false,
                );
              } on ApiException catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                }
              }
            },
            child: const Text('注册并登录'),
          ),
        ],
      ),
    );
  }
}
