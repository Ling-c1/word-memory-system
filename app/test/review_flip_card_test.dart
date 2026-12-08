import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/core/app_theme.dart';
import 'package:word_memory_app/models/word.dart';
import 'package:word_memory_app/services/ab_scheduler.dart';
import 'package:word_memory_app/widgets/review_flip_card.dart';

/// 【AB 间隔调度 · 卡片翻转组件】测试
/// 重点验证：A 阶段出英文、B 阶段出中文、翻面后出「音标 + 释义」，
/// 以及星标（生词本）状态与点击回调，避免真机上才发现布局溢出。
void main() {
  const word = Word(
    id: 1,
    bookId: 1,
    word: 'abandon',
    phonetic: '/əˈbændən/',
    meaning: 'v. 放弃；抛弃',
    sentence: 'He had to abandon the plan.',
    sentenceCn: '他不得不放弃这个计划。',
    imageUrl: null,
    sort: 1,
  );

  Future<void> pumpCard(
    WidgetTester tester, {
    required AbPhase phase,
    required double progress,
    bool inNotebook = false,
    bool? answeredKnown,
    bool dark = true,
    VoidCallback? onToggle,
    VoidCallback? onPlay,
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
            child: ReviewFlipCard(
              word: word,
              phase: phase,
              animation: AlwaysStoppedAnimation(progress),
              inNotebook: inNotebook,
              answeredKnown: answeredKnown,
              onTap: () {},
              onToggleNotebook: onToggle ?? () {},
              onPlay: onPlay ?? () {},
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('A 阶段正面只出英文 + 音标，看不到释义', (tester) async {
    await pumpCard(tester, phase: AbPhase.a, progress: 0);
    expect(find.text('abandon'), findsOneWidget);
    expect(find.text('/əˈbændən/'), findsOneWidget);
    expect(find.text('v. 放弃；抛弃'), findsNothing);
    expect(find.text('A · 英 → 中'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('B 阶段正面出中文释义，不泄露英文', (tester) async {
    await pumpCard(tester, phase: AbPhase.b, progress: 0);
    expect(find.text('v. 放弃；抛弃'), findsOneWidget);
    expect(find.text('abandon'), findsNothing);
    expect(find.text('B · 中 → 英'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('翻面后展示音标 + 释义（答案面）', (tester) async {
    await pumpCard(
      tester,
      phase: AbPhase.a,
      progress: 1,
      answeredKnown: true,
    );
    expect(find.text('abandon'), findsOneWidget);
    expect(find.text('/əˈbændən/'), findsOneWidget);
    expect(find.text('v. 放弃；抛弃'), findsOneWidget);
    expect(find.textContaining('已通过本阶段'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('选不认识时答案面给出「稍后再来一次」提示', (tester) async {
    await pumpCard(
      tester,
      phase: AbPhase.a,
      progress: 1,
      answeredKnown: false,
    );
    expect(find.textContaining('稍后再来一次'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('星标：未加入生词本时是空心星，点击触发回调', (tester) async {
    var tapped = 0;
    await pumpCard(
      tester,
      phase: AbPhase.a,
      progress: 0,
      onToggle: () => tapped++,
    );
    expect(find.byIcon(Icons.star_border_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.star_border_rounded));
    expect(tapped, 1);

    await pumpCard(tester, phase: AbPhase.a, progress: 0, inNotebook: true);
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
  });

  testWidgets('浅色模式下深玻璃卡片同样正常渲染', (tester) async {
    await pumpCard(tester, phase: AbPhase.a, progress: 0, dark: false);
    expect(find.text('abandon'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A 阶段正面有醒目播放按钮，点击只触发朗读不翻面', (tester) async {
    var played = 0;
    await pumpCard(tester,
        phase: AbPhase.a, progress: 0, onPlay: () => played++);
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
    expect(find.text('听发音'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.volume_up_rounded));
    expect(played, 1);
    // 按钮吃掉了点击，不应误触发卡片翻面
    expect(find.text('v. 放弃；抛弃'), findsNothing);
  });

  testWidgets('答案面同样有播放按钮，可再听一遍', (tester) async {
    var played = 0;
    await pumpCard(
      tester,
      phase: AbPhase.a,
      progress: 1,
      answeredKnown: true,
      onPlay: () => played++,
    );
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.volume_up_rounded));
    expect(played, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('B 阶段正面不给播放按钮，避免泄露答案', (tester) async {
    await pumpCard(tester, phase: AbPhase.b, progress: 0);
    expect(find.byIcon(Icons.volume_up_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
