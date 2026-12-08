import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// 全局主题控制：深色 / 浅色 / 跟随系统
///
/// 【跟随系统深浅模式】开启后 ThemeMode.system，手机切深浅色 App 立即跟着变，
/// 拼写卡片、毛玻璃导航这些「跟随主题」的组件也就自动换配色。
class ThemeController {
  static final ValueNotifier<ThemeMode> mode = ValueNotifier(ThemeMode.light);

  /// 是否跟随系统（true 时忽略 [dark]，按手机设置走）
  static bool _followSystem = false;

  /// 上次手动选择的深浅（关掉跟随系统后恢复用它）
  static bool _dark = false;

  static bool get followSystem => _followSystem;

  /// 启动时恢复偏好：老版本只存过「深色模式」开关，没存过跟随系统
  static void init({required bool followSystem, required bool dark}) {
    _followSystem = followSystem;
    _dark = dark;
    mode.value = _resolve();
  }

  static ThemeMode _resolve() => _followSystem
      ? ThemeMode.system
      : (_dark ? ThemeMode.dark : ThemeMode.light);

  static bool get isDark => mode.value == ThemeMode.dark;

  static void toggle() {
    _followSystem = false;
    _dark = !isDark;
    mode.value = _resolve();
  }

  /// 手动选深浅 → 自动退出跟随系统（用户的显式选择优先）
  static void setDark(bool dark) {
    _followSystem = false;
    _dark = dark;
    mode.value = _resolve();
  }

  /// 切换「跟随系统」
  ///
  /// 传 dark 时同时记录当前观感，避免从跟随系统退回手动模式时突然跳色。
  static void setFollowSystem(bool value, {bool? currentDark}) {
    if (currentDark != null) _dark = currentDark;
    _followSystem = value;
    mode.value = _resolve();
  }
}

/// 应用配色（简约沉浸风，参考不背单词的克制留白 + 百词斩的图文辅助）
class AppColors {
  static const primary = Color(0xFF4C7CF3);
  static const primaryDark = Color(0xFF7AA2FF);
  static const success = Color(0xFF3FB6A8);
  static const warning = Color(0xFFF6B73C);
  static const danger = Color(0xFFE86A5E);

  /// 【毛玻璃底部导航】选中项高亮蓝：深玻璃背景上比 primary 再亮一档，避免发灰
  static const navActive = Color(0xFF5B8CFF);

  /// 【毛玻璃底部导航】角标红（比 danger 更饱和，和 iOS 角标观感一致）
  static const badgeRed = Color(0xFFF2453D);

  static const lightBg = Color(0xFFF5F7FB);
  static const lightCard = Colors.white;
  static const lightText = Color(0xFF1F2430);
  static const lightSubText = Color(0xFF8B93A7);

  static const darkBg = Color(0xFF12141B);
  static const darkCard = Color(0xFF1B1F2A);
  static const darkText = Color(0xFFEDEFF5);
  static const darkSubText = Color(0xFF8E96AA);
}

class AppTheme {
  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: AppColors.lightBg,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.lightText,
        displayColor: AppColors.lightText,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: AppColors.lightText,
      ),
      cardTheme: base.cardTheme.copyWith(
        color: AppColors.lightCard,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  static ThemeData dark() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: AppColors.darkBg,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.darkText,
        displayColor: AppColors.darkText,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: AppColors.darkText,
      ),
      cardTheme: base.cardTheme.copyWith(
        color: AppColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  /// 当前主题下的次要文字色
  static Color subText(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkSubText
          : AppColors.lightSubText;
}

/// 页面切换时的轻微过渡动画间隔（毫秒），仅用于统一的转场节奏
const kPageTransitionMs = 220;

/// 触发一次轻量重绘（主题切换后使用）
void repaintNextFrame() {
  SchedulerBinding.instance.addPostFrameCallback((_) {});
}
