import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/core/app_theme.dart';
import 'package:word_memory_app/widgets/spelling_entry_card.dart';

/// 【拼写练习入口卡片】测试
/// 卡片挂在底部导航「生词本」页里，但数据源是「已复习过的词汇」。
/// 这里只验证展示与按钮状态：0 词时禁用、有词时点击回调、深浅色都不溢出。
void main() {
  Future<void> pumpCard(
    WidgetTester tester, {
    required int count,
    required VoidCallback onTap,
    bool dark = true,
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
          body: Padding(
            padding: const EdgeInsets.all(18),
            child: SingleChildScrollView(
              child: SpellingEntryCard(count: count, onTap: onTap),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('有已复习词汇：显示数量，点击回调一次', (tester) async {
    var tapped = 0;
    await pumpCard(tester, count: 12, onTap: () => tapped++);

    expect(find.text('拼写练习'), findsOneWidget);
    expect(find.text('12 词'), findsOneWidget);
    expect(find.textContaining('独立于生词本'), findsOneWidget);

    await tester.tap(find.text('开始拼写（12 个）'));
    expect(tapped, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('没有已复习词汇：按钮禁用，不触发回调', (tester) async {
    var tapped = 0;
    await pumpCard(tester, count: 0, onTap: () => tapped++);

    expect(find.text('复习几个词后可以来拼写'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNull);

    await tester.tap(find.text('复习几个词后可以来拼写'));
    expect(tapped, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('浅色模式同样正常渲染，不溢出', (tester) async {
    await pumpCard(tester, count: 128, onTap: () {}, dark: false);
    expect(find.text('128 词'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
