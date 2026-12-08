import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/core/app_theme.dart';
import 'package:word_memory_app/widgets/new_target_dialog.dart';

/// 【今日新学目标弹窗】测试
/// 校验回显、越界提示、0 值提示、词库余量提示，以及确认 / 取消的返回值。
void main() {
  Future<void> openDialog(
    WidgetTester tester, {
    required int available,
    required int doneToday,
    required int initialTarget,
    bool dark = true,
    ValueChanged<int?>? onPicked,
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
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                final picked = await showNewTargetDialog(
                  ctx,
                  available: available,
                  doneToday: doneToday,
                  initialTarget: initialTarget,
                );
                onPicked?.call(picked);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('回显目标、校验越界、0 值与余量提示，保存返回数字', (tester) async {
    int? picked = -1;
    await openDialog(
      tester,
      available: 100,
      doneToday: 12,
      initialTarget: 30,
      onPicked: (v) => picked = v,
    );

    expect(find.text('今日新学目标'), findsOneWidget);
    expect(find.text('今日计划新学词数'), findsOneWidget);
    expect(find.text('今日已学新词'), findsOneWidget);
    expect(find.text('12'), findsOneWidget); // 只读已完成
    expect(find.text('30'), findsOneWidget); // 回显目标

    await tester.enterText(find.byType(TextField), '600');
    await tester.pump();
    expect(find.text('单日最多 500 个'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.text('请输入今天的新词数量'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    expect(find.text('填 0 表示今天不学新词，只复习到期的词'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '20');
    await tester.pump();
    expect(find.text('词库里还剩 100 个没学过的词，今天学 20 个'), findsOneWidget);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(picked, 20);
    expect(tester.takeException(), isNull);
  });

  testWidgets('词库已经没有新词时给出提示', (tester) async {
    await openDialog(tester, available: 0, doneToday: 0, initialTarget: 0);

    expect(find.text('词库里没有未学过的词了'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '20');
    await tester.pump();
    expect(find.text('词库里的词都学过了，可以去「词库」导入新词本'), findsOneWidget);
  });

  testWidgets('取消返回 null', (tester) async {
    int? picked = -1;
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                picked = await showNewTargetDialog(
                  ctx,
                  available: 50,
                  doneToday: 0,
                  initialTarget: 20,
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
