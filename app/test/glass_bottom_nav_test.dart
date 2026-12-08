import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/core/app_theme.dart';
import 'package:word_memory_app/widgets/glass_bottom_nav.dart';

/// 【毛玻璃底部导航】组件测试
/// 没有真机的情况下，主要验证：五项均分不溢出、选中/未选中配色、角标数字与 99+ 截断、
/// 点击回调索引正确。
void main() {
  const items = [
    GlassNavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: '首页'),
    GlassNavItem(
        icon: Icons.star_border_rounded,
        activeIcon: Icons.star_rounded,
        label: '生词本',
        badge: 75),
    GlassNavItem(icon: Icons.menu_book_outlined, activeIcon: Icons.menu_book_rounded, label: '词库'),
    GlassNavItem(
        icon: Icons.insights_outlined, activeIcon: Icons.insights_rounded, label: '统计'),
    GlassNavItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: '我的'),
  ];

  Future<void> pumpNav(
    WidgetTester tester, {
    int index = 0,
    bool dark = true,
    List<GlassNavItem> navItems = items,
    ValueChanged<int>? onTap,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: Scaffold(
          extendBody: true,
          body: const SizedBox.expand(),
          bottomNavigationBar: GlassBottomNav(
            currentIndex: index,
            items: navItems,
            onTap: onTap ?? (_) {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Color? colorOf(WidgetTester tester, String label) {
    final p = tester.renderObject<RenderParagraph>(find.text(label));
    return p.text.style?.color;
  }

  testWidgets('五项导航全部渲染，且不溢出', (tester) async {
    await pumpNav(tester);
    for (final it in items) {
      expect(find.text(it.label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('选中项图标与文字为高亮蓝，未选中为浅灰', (tester) async {
    await pumpNav(tester, index: 2);

    expect(colorOf(tester, '词库'), AppColors.navActive);
    expect(colorOf(tester, '首页'), isNot(AppColors.navActive));

    // 未选中是半透明白（0.44）
    final idle = colorOf(tester, '首页');
    expect(idle, isNotNull);
    expect(idle!.a, closeTo(0.44, 0.02));

    // 选中项用的是 activeIcon
    expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
    expect(find.byIcon(Icons.menu_book_outlined), findsNothing);
  });

  testWidgets('角标显示数字，超过 99 截断为 99+', (tester) async {
    await pumpNav(tester, index: 1);
    expect(find.text('75'), findsOneWidget);

    await pumpNav(tester, index: 1, navItems: const [
      GlassNavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: '首页'),
      GlassNavItem(icon: Icons.star_border_rounded, activeIcon: Icons.star, label: '生词本', badge: 128),
    ]);
    expect(find.text('99+'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('角标在未选中项上也显示；没有角标时不渲染红色数字', (tester) async {
    // 当前在首页，生词本未选中，但角标 75 依然要显示
    await pumpNav(tester, index: 0);
    expect(find.text('75'), findsOneWidget);

    // 全部不带角标时不出现任何数字
    await pumpNav(tester, index: 0, navItems: const [
      GlassNavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: '首页'),
      GlassNavItem(icon: Icons.star_border_rounded, activeIcon: Icons.star, label: '生词本'),
    ]);
    expect(find.text('75'), findsNothing);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('点击第 N 项回调索引 N', (tester) async {
    int? tapped;
    await pumpNav(tester, onTap: (i) => tapped = i);
    await tester.tap(find.text('统计'));
    await tester.pumpAndSettle();
    expect(tapped, 3);

    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    expect(tapped, 4);
  });

  testWidgets('浅色模式下同样使用深玻璃，文字仍为白/浅灰', (tester) async {
    await pumpNav(tester, index: 0, dark: false);
    expect(colorOf(tester, '首页'), AppColors.navActive);
    final idle = colorOf(tester, '词库');
    expect(idle!.r, greaterThan(0.9)); // 浅灰/白，不是深色字
    expect(tester.takeException(), isNull);
  });
}
