import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/models/word.dart';
import 'package:word_memory_app/services/ab_scheduler.dart';

/// 【AB 间隔调度】状态机单元测试
/// 覆盖产品定义的完整流转：
///   A 认识 → 打标记回队尾（中间要穿插别的词）
///   A 不认识 → 清空标记回队尾，下次重走 A
///   带标记的词被抽到 → 跑 B
///   B 认识 → 双阶段通关出队，计入完成
///   B 不认识 → 清空 A 标记，从头重走 A
///   仅 A 通过不计入完成
void main() {
  Word w(int id) => Word(
        id: id,
        bookId: 1,
        word: 'w$id',
        phonetic: '/w$id/',
        meaning: '词$id',
        sentence: '',
        sentenceCn: '',
        imageUrl: null,
        sort: id,
      );

  AbCard card(int id) => AbCard(word: w(id), bookId: 1);

  group('AB 两阶段流转', () {
    test('A 通过后不会立刻考 B，而是回到队尾穿插其它单词', () {
      final s = AbSession([card(1), card(2), card(3)]);
      expect(s.current!.word.id, 1);
      expect(s.current!.phase, AbPhase.a);

      final out = s.answer(known: true);
      expect(out.phase, AbPhase.a);
      expect(out.aPassed, isTrue);
      expect(out.passedBoth, isFalse);
      expect(s.completed, 0, reason: '仅 A 通过不算完成');

      s.commit();
      // 队首换成了第 2 个词，第 1 个词带着 A 标记去了队尾
      expect(s.current!.word.id, 2);
      expect(s.current!.phase, AbPhase.a);
      expect(s.remaining, 3);
    });

    test('再次抽到带 A 标记的词才执行 B，B 通过后出队并计入完成', () {
      final s = AbSession([card(1), card(2), card(3)]);

      // 三张卡都先过 A
      for (var i = 0; i < 3; i++) {
        s.answer(known: true);
        s.commit();
      }

      // 全部回到 B 阶段，且首张是 1 号
      expect(s.current!.word.id, 1);
      expect(s.current!.phase, AbPhase.b);

      final out = s.answer(known: true);
      expect(out.phase, AbPhase.b);
      expect(out.passedBoth, isTrue);
      expect(s.completed, 1);
      s.commit();

      // 通关的卡出队，不再回来
      expect(s.remaining, 2);
      expect(s.current!.word.id, 2);
      expect(s.current!.phase, AbPhase.b);
    });

    test('A 不认识：清空标记回队尾，下次仍然从 A 开始', () {
      final s = AbSession([card(1), card(2)]);
      final out = s.answer(known: false);
      expect(out.phase, AbPhase.a);
      expect(out.aPassed, isFalse);
      expect(out.passedBoth, isFalse);
      s.commit();

      // 下一轮抽到 1 号时还是 A
      s.answer(known: true);
      s.commit();
      expect(s.current!.word.id, 1);
      expect(s.current!.phase, AbPhase.a);
    });

    test('B 不认识：清空 A 标记，下次从头跑 A 且不计入完成', () {
      final s = AbSession([card(1)]);
      // 单张卡时 A 通过后立刻轮到自己跑 B（没有别的词可穿插）
      s.answer(known: true);
      s.commit();
      expect(s.current!.phase, AbPhase.b);

      final out = s.answer(known: false);
      expect(out.phase, AbPhase.b);
      expect(out.aPassed, isFalse);
      expect(out.passedBoth, isFalse);
      expect(s.completed, 0);
      s.commit();

      expect(s.current!.phase, AbPhase.a);
      expect(s.current!.aPassed, isFalse);
      expect(s.finished, isFalse);
    });

    test('单张卡：A+B 都通过后队列结束', () {
      final s = AbSession([card(1)]);
      s.answer(known: true);
      s.commit();
      s.answer(known: true);
      expect(s.completed, 1);
      s.commit();
      expect(s.finished, isTrue);
      expect(s.current, isNull);
      expect(s.progress, 1.0);
    });

    test('进度按「双阶段通关数 / 总卡片数」计算', () {
      final s = AbSession([card(1), card(2)]);
      expect(s.progress, 0.0);
      s.answer(known: true);
      s.commit();
      expect(s.progress, 0.0, reason: 'A 通过不推进进度');
      s.answer(known: true);
      s.commit();
      // 两张都过了 A，开始 B
      s.answer(known: true);
      s.commit();
      expect(s.completed, 1);
      expect(s.progress, 0.5);
    });

    test('answer 之后 commit 之前，队首仍是刚作答的那张（翻面展示答案用）', () {
      final s = AbSession([card(1), card(2)]);
      s.answer(known: true);
      expect(s.answered, isTrue);
      expect(s.current!.word.id, 1, reason: '还没 commit，卡片留在队首');
      s.commit();
      expect(s.answered, isFalse);
      expect(s.current!.word.id, 2);
    });

    test('fromWords 会带上词本映射与新词标记', () {
      final s = AbSession.fromWords(
        [w(1), w(2)],
        bookIdOfWord: {1: 9, 2: 8},
        newWordIds: {2},
      );
      expect(s.current!.bookId, 9);
      expect(s.current!.isNewWord, isFalse);
      s.answer(known: false);
      s.commit();
      expect(s.current!.bookId, 8);
      expect(s.current!.isNewWord, isTrue);
      expect(s.total, 2);
    });
  });
}
