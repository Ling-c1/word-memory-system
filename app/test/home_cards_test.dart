import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/core/app_theme.dart';
import 'package:word_memory_app/services/study_service.dart';
import 'package:word_memory_app/widgets/home_summary_cards.dart';
import 'package:word_memory_app/widgets/review_target_dialog.dart';

/// 【首页毛玻璃卡片】【复习任务弹窗】的组件测试
/// 主要目的：在没有真机的情况下发现布局溢出、输入校验失效等问题
void main() {
  const summary = HomeSummary(
    learnCount: 20,
    reviewCount: 68,
    reviewDoneToday: 12,
    newDoneToday: 0,
    targetToday: 30,
  );

  Future<void> pumpCards(WidgetTester tester, {required bool dark}) async {
    tester.view.physicalSize = const Size(1170, 2532); // iPhone 13 尺寸
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: const [HomeSummaryCards(initialSummary: summary)],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('首页双卡片在深色模式下正常渲染且不溢出', (tester) async {
    await pumpCards(tester, dark: true);
    expect(find.text('Learn'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('68'), findsOneWidget);
    // 布局溢出会在这里抛错
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页双卡片在浅色模式下正常渲染且不溢出', (tester) async {
    await pumpCards(tester, dark: false);
    expect(find.text('Learn'), findsOneWidget);
    expect(find.text('68'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('卡片的两个数字等宽并排（左右各占一半）', (tester) async {
    await pumpCards(tester, dark: true);
    final learn = tester.getRect(find.text('Learn'));
    final review = tester.getRect(find.text('Review'));
    expect(learn.left < review.left, isTrue);
    final gap = review.left - learn.left;
    expect(gap > 100, isTrue, reason: '两张卡片应该明显分开');
  });

  testWidgets('复习弹窗：回显上次目标、越界实时报错、0 值有提示', (tester) async {
    int? picked;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                picked = await showReviewTargetDialog(
                  ctx,
                  dueTotal: 68,
                  doneToday: 12,
                  initialTarget: 30,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('今日复习任务'), findsOneWidget);
    expect(find.text('今日计划复习词数'), findsOneWidget);
    expect(find.text('今日已复习完成'), findsOneWidget);
    expect(find.text('12'), findsOneWidget); // 只读的已完成数
    expect(find.text('30'), findsOneWidget); // 回显上次填的目标

    // 超出 500 → 实时提示
    await tester.enterText(find.byType(TextField), '600');
    await tester.pump();
    expect(find.text('单日最多 500 个'), findsOneWidget);

    // 清空 → 提示必填
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.text('请输入今天的复习数量'), findsOneWidget);

    // 填 0 → 顺延提示
    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    expect(find.text('填 0 表示今天不复习，全部顺延到明天'), findsOneWidget);

    // 改成 25 并开始
    await tester.enterText(find.byType(TextField), '25');
    await tester.pump();
    expect(find.textContaining('剩下 43 个会顺延到明天'), findsOneWidget);

    await tester.tap(find.text('开始复习'));
    await tester.pumpAndSettle();
    expect(picked, 25);
    expect(tester.takeException(), isNull);
  });

  testWidgets('复习弹窗：取消返回 null', (tester) async {
    int? picked = -1;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                picked = await showReviewTargetDialog(
                  ctx,
                  dueTotal: 5,
                  doneToday: 0,
                  initialTarget: 5,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
  });
}
