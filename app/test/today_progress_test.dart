import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/core/app_theme.dart';
import 'package:word_memory_app/services/study_service.dart';
import 'package:word_memory_app/widgets/today_progress_card.dart';

/// 【首页今日进度（拆分版）】测试
/// 1. HomeSummary 的进度算法：设了目标按目标，没设目标按「已做 + 还剩」
/// 2. 卡片渲染：两条进度、百分比、目标胶囊文案与点击回调、深浅色不溢出
void main() {
  group('HomeSummary 进度算法', () {
    test('设了新学目标：分母用目标，Learn 卡片显示目标剩余', () {
      const s = HomeSummary(
        learnCount: 20,
        reviewCount: 68,
        reviewDoneToday: 12,
        newDoneToday: 10,
        targetToday: 60,
        newTargetToday: 30,
        newAvailable: 1000,
      );
      expect(s.newTargetDenominator, 30);
      expect(s.newProgress, closeTo(10 / 30, 1e-9));
      expect(s.learnRemaining, 20); // 30 - 10
      expect(s.reviewTargetDenominator, 60);
      expect(s.reviewProgress, closeTo(12 / 60, 1e-9));
    });

    test('没设新学目标：分母回落到「已学 + 各词本今日可学」', () {
      const s = HomeSummary(
        learnCount: 20,
        reviewCount: 40,
        reviewDoneToday: 5,
        newDoneToday: 5,
        targetToday: 0,
      );
      expect(s.newTargetDenominator, 25);
      expect(s.newProgress, closeTo(0.2, 1e-9));
      expect(s.learnRemaining, 20);
      expect(s.reviewTargetDenominator, 45);
      expect(s.reviewProgress, closeTo(5 / 45, 1e-9));
    });

    test('目标大于可学总量时按可学总量算，进度能走到 100%', () {
      const s = HomeSummary(
        learnCount: 3,
        reviewCount: 0,
        reviewDoneToday: 0,
        newDoneToday: 10,
        targetToday: 0,
        newTargetToday: 50,
        newAvailable: 3,
      );
      expect(s.newTargetDenominator, 13); // 10 已学 + 3 可学
      expect(s.learnRemaining, 3);
      expect(s.newProgress, closeTo(10 / 13, 1e-9));
    });

    test('目标已完成时 Learn 卡片显示 0，不会出负数', () {
      const s = HomeSummary(
        learnCount: 20,
        reviewCount: 0,
        reviewDoneToday: 0,
        newDoneToday: 30,
        targetToday: 0,
        newTargetToday: 30,
        newAvailable: 100,
      );
      expect(s.learnRemaining, 0);
      expect(s.newProgress, 1.0);
    });
  });

  group('TodayProgressCard', () {
    Future<void> pumpCard(
      WidgetTester tester, {
      required HomeSummary summary,
      required bool dark,
      VoidCallback? onNew,
      VoidCallback? onReview,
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
              child: TodayProgressCard(
                summary: summary,
                onEditNewTarget: onNew ?? () {},
                onEditReviewTarget: onReview ?? () {},
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    const split = HomeSummary(
      learnCount: 20,
      reviewCount: 28,
      reviewDoneToday: 40,
      newDoneToday: 12,
      targetToday: 60,
      newTargetToday: 30,
      newAvailable: 500,
    );

    testWidgets('两条进度各显示「已完成 / 目标」和百分比', (tester) async {
      await pumpCard(tester, summary: split, dark: true);

      expect(find.text('今日进度'), findsOneWidget);
      expect(find.text('新学'), findsOneWidget);
      expect(find.text('复习'), findsOneWidget);
      expect(find.text('12 / 30'), findsOneWidget);
      expect(find.text('40 / 60'), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);
      expect(find.text('67%'), findsOneWidget);
      // 两个目标都设过 → 都是「改目标」
      expect(find.text('改目标'), findsNWidgets(2));
      expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('未设目标时胶囊显示「设目标」，点击分别回调', (tester) async {
      var newTaps = 0;
      var reviewTaps = 0;
      await pumpCard(
        tester,
        summary: const HomeSummary(
          learnCount: 20,
          reviewCount: 28,
          reviewDoneToday: 0,
          newDoneToday: 0,
          targetToday: 0,
        ),
        dark: true,
        onNew: () => newTaps++,
        onReview: () => reviewTaps++,
      );

      expect(find.text('设目标'), findsNWidgets(2));
      await tester.tap(find.text('设目标').first);
      expect(newTaps, 1);
      await tester.tap(find.text('设目标').last);
      expect(reviewTaps, 1);
    });

    testWidgets('浅色模式同样正常渲染，不溢出', (tester) async {
      await pumpCard(tester, summary: split, dark: false);
      expect(find.text('12 / 30'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
