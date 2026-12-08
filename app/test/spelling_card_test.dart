import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/core/app_theme.dart';
import 'package:word_memory_app/models/word.dart';
import 'package:word_memory_app/pages/spelling_page.dart';
import 'package:word_memory_app/services/audio_service.dart';
import 'package:word_memory_app/widgets/spelling_card.dart';

/// 【拼写练习】组件测试
/// 覆盖规则：拼完自动校验 / 拼对不自动跳词 / 拼错显示正确拼写 / 重新输入提示消失 /
/// 深浅配色跟随系统 / 播放按钮 / 切词自动朗读。
void main() {
  const abandon = Word(
    id: 1,
    bookId: 1,
    word: 'abandon',
    phonetic: '/əˈbændən/',
    meaning: '放弃；抛弃',
    sentence: '',
    sentenceCn: '',
    imageUrl: null,
    sort: 1,
  );

  const brisk = Word(
    id: 2,
    bookId: 1,
    word: 'brisk',
    phonetic: '/brɪsk/',
    meaning: '轻快的；活泼的',
    sentence: '',
    sentenceCn: '',
    imageUrl: null,
    sort: 2,
  );

  Future<void> pumpCard(
    WidgetTester tester, {
    required ValueChanged<bool> onSolved,
    VoidCallback? onPlay,
    bool? systemDark,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (systemDark != null) {
      tester.platformDispatcher.platformBrightnessTestValue =
          systemDark ? Brightness.dark : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    }

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        // 跟随系统：验证卡片深浅配色确实按系统亮度切换
        themeMode: ThemeMode.system,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Expanded(
                  child: SpellingCard(
                    word: abandon,
                    onPlay: onPlay ?? () {},
                    onSolved: onSolved,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> pumpPage(WidgetTester tester, List<Word> words) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: SpellingPage(words: words),
      ),
    ));
    await tester.pumpAndSettle();
  }

  group('拼写校验', () {
    testWidgets('拼写未完成时不校验', (tester) async {
      final results = <bool>[];
      await pumpCard(tester, onSolved: results.add);

      await tester.enterText(find.byType(TextField), 'aban');
      await tester.pumpAndSettle();

      expect(results, isEmpty);
      expect(find.byKey(const ValueKey('wrong')), findsNothing);
      expect(find.byKey(const ValueKey('correct')), findsNothing);
    });

    testWidgets('拼写完成且正确 → 显示正确提示并通知外部', (tester) async {
      final results = <bool>[];
      await pumpCard(tester, onSolved: results.add);

      await tester.enterText(find.byType(TextField), 'abandon');
      await tester.pumpAndSettle();

      expect(results, [true]);
      expect(find.byKey(const ValueKey('correct')), findsOneWidget);
      expect(find.text('拼写正确，点下方按钮进入下一个'), findsOneWidget);
      expect(find.byKey(const ValueKey('wrong')), findsNothing);
    });

    testWidgets('大小写与前后空格不影响判断', (tester) async {
      final results = <bool>[];
      await pumpCard(tester, onSolved: results.add);

      await tester.enterText(find.byType(TextField), '  ABANDON ');
      await tester.pumpAndSettle();

      expect(results, [true]);
    });

    testWidgets('拼写错误 → 输入框下方显示正确拼写', (tester) async {
      final results = <bool>[];
      await pumpCard(tester, onSolved: results.add);

      await tester.enterText(find.byType(TextField), 'abandox');
      await tester.pumpAndSettle();

      expect(results, [false]);
      expect(find.byKey(const ValueKey('wrong')), findsOneWidget);
      expect(find.text('正确拼写'), findsOneWidget);
      // 正确单词出现在「正确拼写」提示区里
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('wrong')),
          matching: find.text('abandon'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('重新输入时，正确拼写提示自动消失', (tester) async {
      final results = <bool>[];
      await pumpCard(tester, onSolved: results.add);

      await tester.enterText(find.byType(TextField), 'abandox');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('wrong')), findsOneWidget);

      // 删掉一个字母重新拼（未拼完）
      await tester.enterText(find.byType(TextField), 'abando');
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('wrong')), findsNothing);
      expect(find.text('正确拼写'), findsNothing);
      expect(results, [false]);
    });

    testWidgets('拼错后再拼对 → 提示从红色换成绿色', (tester) async {
      final results = <bool>[];
      await pumpCard(tester, onSolved: results.add);

      await tester.enterText(find.byType(TextField), 'abandox');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'abandon');
      await tester.pumpAndSettle();

      expect(results, [false, true]);
      expect(find.byKey(const ValueKey('wrong')), findsNothing);
      expect(find.byKey(const ValueKey('correct')), findsOneWidget);
    });

    testWidgets('拼对后输入框锁定，不能再改', (tester) async {
      await pumpCard(tester, onSolved: (_) {});

      await tester.enterText(find.byType(TextField), 'abandon');
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isTrue);
    });
  });

  group('卡片外观', () {
    testWidgets('播放按钮可点击并回调', (tester) async {
      var plays = 0;
      await pumpCard(tester, onSolved: (_) {}, onPlay: () => plays++);

      expect(find.text('听发音'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.volume_up_rounded));
      await tester.pumpAndSettle();

      expect(plays, 1);
    });

    testWidgets('系统深色 → 卡片文字为白色', (tester) async {
      await pumpCard(tester, onSolved: (_) {}, systemDark: true);

      final style = tester.widget<Text>(find.text('放弃；抛弃')).style!;
      expect(style.color, Colors.white);
    });

    testWidgets('系统浅色 → 卡片文字为深色', (tester) async {
      await pumpCard(tester, onSolved: (_) {}, systemDark: false);

      final style = tester.widget<Text>(find.text('放弃；抛弃')).style!;
      expect(style.color, AppColors.lightText);
    });
  });

  group('练习页流程', () {
    setUp(() => AudioService.debugPlayHook = null);
    tearDown(() => AudioService.debugPlayHook = null);

    testWidgets('进入即朗读，拼对前不能进入下一个', (tester) async {
      final played = <String>[];
      AudioService.debugPlayHook = played.add;

      await pumpPage(tester, [abandon, brisk]);
      await tester.pumpAndSettle();

      expect(played, ['abandon']);
      expect(find.text('第 1 / 2 个'), findsOneWidget);

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
      expect(find.text('拼对后才能进入下一个'), findsOneWidget);
    });

    testWidgets('拼对后等待手动点击，不自动跳词', (tester) async {
      AudioService.debugPlayHook = (_) {};
      await pumpPage(tester, [abandon, brisk]);

      await tester.enterText(find.byType(TextField), 'abandon');
      await tester.pumpAndSettle();

      // 等 3 秒：仍停在第 1 个词
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('第 1 / 2 个'), findsOneWidget);

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNotNull);
      expect(find.text('下一个'), findsOneWidget);
    });

    testWidgets('点击下一个 → 换词并自动朗读新词', (tester) async {
      final played = <String>[];
      AudioService.debugPlayHook = played.add;

      await pumpPage(tester, [abandon, brisk]);
      await tester.enterText(find.byType(TextField), 'abandon');
      await tester.pumpAndSettle();

      await tester.tap(find.text('下一个'));
      await tester.pumpAndSettle();

      expect(played, ['abandon', 'brisk']);
      expect(find.text('第 2 / 2 个'), findsOneWidget);
      expect(find.text('轻快的；活泼的'), findsOneWidget);
      expect(find.text('完成练习'), findsNothing);
    });

    testWidgets('最后一个词拼对后按钮变成「完成练习」', (tester) async {
      AudioService.debugPlayHook = (_) {};
      await pumpPage(tester, [brisk]);

      await tester.enterText(find.byType(TextField), 'brisk');
      await tester.pumpAndSettle();

      expect(find.text('完成练习'), findsOneWidget);
    });
  });
}
