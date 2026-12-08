import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/core/constants.dart';
import 'package:word_memory_app/models/study_record.dart';
import 'package:word_memory_app/services/review_algorithm.dart';

/// 艾宾浩斯复习算法回归测试
/// 重点是"只按自然天计算"和"三档结果"的规则，与后端 ReviewAlgorithm 保持一致
void main() {
  group('日期工具（只按自然天，不含时分秒）', () {
    test('跨月加天数', () {
      expect(DateUtil.addDays('2026-01-31', 1), '2026-02-01');
      expect(DateUtil.addDays('2026-12-31', 1), '2027-01-01');
    });

    test('相差天数按日历日计算', () {
      expect(DateUtil.diffDays('2026-11-01', '2026-11-10'), 9);
      expect(DateUtil.diffDays('2026-11-10', '2026-11-10'), 0);
    });
  });

  group('新词首次学习', () {
    test('无论认识与否，首次都排到 1 天后', () {
      for (final result in [StudyResult.know, StudyResult.vague, StudyResult.unknown]) {
        final r = StudyRecord(wordId: 1, bookId: 1);
        ReviewAlgorithm.firstStudy(r, result, '2026-11-10');
        expect(r.stage, 1);
        expect(r.reviewCount, 1);
        expect(r.nextReviewDate, '2026-11-11');
        expect(r.firstStudyDate, '2026-11-10');
      }
    });
  });

  group('认识：沿 1/2/4/7/15/30 前进', () {
    test('连续认识时复习间隔逐级放大', () {
      final r = StudyRecord(wordId: 1, bookId: 1);
      ReviewAlgorithm.firstStudy(r, StudyResult.know, '2026-11-01');
      expect(r.nextReviewDate, '2026-11-02'); // +1

      ReviewAlgorithm.review(r, StudyResult.know, '2026-11-02');
      expect(r.stage, 2);
      expect(r.nextReviewDate, '2026-11-04'); // +2

      ReviewAlgorithm.review(r, StudyResult.know, '2026-11-04');
      expect(r.stage, 3);
      expect(r.nextReviewDate, '2026-11-08'); // +4

      ReviewAlgorithm.review(r, StudyResult.know, '2026-11-08');
      expect(r.stage, 4);
      expect(r.nextReviewDate, '2026-11-15'); // +7
    });

    test('走完整条曲线后标记为掌握', () {
      final r = StudyRecord(wordId: 2, bookId: 1);
      ReviewAlgorithm.firstStudy(r, StudyResult.know, '2026-11-01');
      // 依次在到期日选择"认识"，直到阶段达到曲线长度
      var date = r.nextReviewDate!;
      for (var i = 0; i < kReviewNodes.length; i++) {
        ReviewAlgorithm.review(r, StudyResult.know, date);
        date = r.nextReviewDate!;
      }
      expect(r.stage, kReviewNodes.length);
      expect(r.mastered, 1);
    });
  });

  group('模糊：间隔减半，向上取整，最小 1 天', () {
    test('4 天间隔减半为 2 天', () {
      final r = StudyRecord(
        wordId: 3,
        bookId: 1,
        stage: 3,
        reviewCount: 2,
        lastReviewDate: '2026-11-01',
        nextReviewDate: '2026-11-05', // 实际间隔 4 天
      );
      ReviewAlgorithm.review(r, StudyResult.vague, '2026-11-05');
      expect(r.nextReviewDate, '2026-11-07'); // 4/2 = 2 天
      expect(r.stage, 3); // 阶段不回退
    });

    test('1 天间隔减半仍为 1 天（不会变成 0）', () {
      final r = StudyRecord(
        wordId: 4,
        bookId: 1,
        stage: 1,
        reviewCount: 1,
        lastReviewDate: '2026-11-01',
        nextReviewDate: '2026-11-02',
      );
      ReviewAlgorithm.review(r, StudyResult.vague, '2026-11-02');
      expect(r.nextReviewDate, '2026-11-03');
      expect(r.stage, 1);
    });

    test('奇数间隔向上取整：3 天 → 2 天', () {
      final r = StudyRecord(
        wordId: 5,
        bookId: 1,
        stage: 2,
        reviewCount: 1,
        lastReviewDate: '2026-11-01',
        nextReviewDate: '2026-11-04', // 3 天
      );
      ReviewAlgorithm.review(r, StudyResult.vague, '2026-11-04');
      expect(r.nextReviewDate, '2026-11-06'); // ceil(3/2) = 2
    });
  });

  group('不认识：重置进度，1 天后再来', () {
    test('从高阶段直接打回第 1 阶段', () {
      final r = StudyRecord(
        wordId: 6,
        bookId: 1,
        stage: 5,
        reviewCount: 4,
        lastReviewDate: '2026-11-01',
        nextReviewDate: '2026-11-16',
      );
      ReviewAlgorithm.review(r, StudyResult.unknown, '2026-11-16');
      expect(r.stage, 1);
      expect(r.mastered, 0);
      expect(r.nextReviewDate, '2026-11-17');
      expect(r.reviewCount, 5); // 累计复习次数继续增加
    });
  });

  group('到期判断', () {
    test('今天或过期都算到期，未来不算', () {
      final r = StudyRecord(wordId: 7, bookId: 1, stage: 1, nextReviewDate: '2026-11-10');
      expect(ReviewAlgorithm.isDue(r, '2026-11-10'), isTrue);
      expect(ReviewAlgorithm.isDue(r, '2026-11-11'), isTrue);
      expect(ReviewAlgorithm.isDue(r, '2026-11-09'), isFalse);
    });

    test('已掌握的单词不再进入到期队列', () {
      final r = StudyRecord(wordId: 8, bookId: 1, stage: 6, mastered: 1, nextReviewDate: '2026-11-01');
      expect(ReviewAlgorithm.isDue(r, '2026-11-10'), isFalse);
    });
  });
}
