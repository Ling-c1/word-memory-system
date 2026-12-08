import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'core/api_client.dart';
import 'core/app_theme.dart';
import 'core/constants.dart';
import 'db/local_store.dart';
import 'pages/consent_page.dart';
import 'pages/home_page.dart';
import 'pages/login_page.dart';

/// 应用入口
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 1. 初始化本地缓存（单词库、学习记录、队列）
  await LocalStore.init();
  // 2. 恢复上次填写的后端地址（真机安装后只需设置一次）
  final savedServer = LocalStore.serverUrl;
  if (savedServer.isNotEmpty) ApiConfig.setBaseUrl(savedServer);
  // 3. 初始化网络层（自动带 token）
  Api.init();
  // 4. 恢复主题偏好（跟随系统 / 手动深浅）
  ThemeController.init(
    followSystem: LocalStore.followSystem,
    dark: LocalStore.darkMode,
  );
  // 注意：TTS 引擎在首次真正朗读时才初始化，避免在用户同意隐私政策前调动系统组件

  runApp(const WordMemoryApp());
}

class WordMemoryApp extends StatelessWidget {
  const WordMemoryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, mode, _) {
        return ScreenUtilInit(
          designSize: const Size(390, 844),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (context, child) {
            return MaterialApp(
              title: '单词记忆',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: mode,
              home: child,
            );
          },
          // 未同意隐私政策先走授权页；已登录直接进主页，否则进登录页（离线也能进入本地词本）
          child: !LocalStore.hasConsent
              ? const ConsentPage()
              : (LocalStore.isLogin ? const HomePage() : const LoginPage()),
        );
      },
    );
  }
}
