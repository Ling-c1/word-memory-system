import '../core/constants.dart';
import '../models/study_record.dart';

/// 日期工具：统一 yyyy-MM-dd，全天判断只按自然天
class DateUtil {
  static String ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String today() => ymd(DateTime.now());

  static String addDays(String date, int days) {
    final d = DateTime.parse(date);
    return ymd(DateTime(d.year, d.month, d.day + days));
  }

  /// 两个日期之间相差的自然天数（b - a）
  static int diffDays(String a, String b) {
    final da = DateTime.parse(a);
    final db = DateTime.parse(b);
    return DateTime(db.year, db.month, db.day)
        .difference(DateTime(da.year, da.month, da.day))
        .inDays;
  }
}

/**
 * ============================================================
 * 【重点一】艾宾浩斯记忆曲线（客户端版本，与后端规则完全一致）
 * ============================================================
 * 复习节点（天）：1 → 2 → 4 → 7 → 15 → 30
 * 全程只用日期字符串比较，不存在分钟 / 小时节点。
 *
 * stage = 已消耗的间隔数：
 *   0 未学习 ｜ 1 已排 1 天后 ｜ 2 已排 2 天后 … ｜ 6 曲线走完（掌握）
 *
 * 三档结果：
 *   认识   → 取曲线下一个节点
 *   模糊   → 间隔减半（向上取整，最小 1 天），阶段不回退
 *   不认识 → 重置进度，1 天后再复习
 * ============================================================
 */
class ReviewAlgorithm {
  /// 首次学习新词：1 天后复习
  static void firstStudy(StudyRecord r, int result, String date) {
    r.firstStudyDate = date;
    r.lastReviewDate = date;
    r.stage = 1;
    r.reviewCount = 1;
    r.mastered = 0;
    r.lastResult = result;
    r.nextReviewDate = DateUtil.addDays(date, kReviewNodes[0]);
  }

  /// 复习已有单词
  static void review(StudyRecord r, int result, String date) {
    final stage = r.stage;
    // 必须在覆盖 lastReviewDate 之前算间隔：这里依赖"上次复习日 → 本次计划复习日"的差值，
    // 先覆盖会让差值变成 0 或负数，"模糊"档就只能退化成理论节点，真实间隔被忽略
    final gap = _currentGap(r, stage);
    r.lastReviewDate = date;
    r.reviewCount = r.reviewCount + 1;
    r.lastResult = result;

    if (result == StudyResult.unknown) {
      // 不认识：重置记忆进度
      r.stage = 1;
      r.mastered = 0;
      r.nextReviewDate = DateUtil.addDays(date, kReviewNodes[0]);
      return;
    }

    if (result == StudyResult.vague) {
      // 模糊：间隔减半，向上取整，最小 1 天
      final nextGap = (gap / 2).ceil() < 1 ? 1 : (gap / 2).ceil();
      r.stage = stage < 1 ? 1 : stage;
      r.mastered = 0;
      r.nextReviewDate = DateUtil.addDays(date, nextGap);
      return;
    }

    // 认识：沿曲线跳到下一个节点
    if (stage >= kReviewNodes.length) {
      r.stage = kReviewNodes.length;
      r.mastered = 1;
      r.nextReviewDate = DateUtil.addDays(date, kReviewNodes.last);
    } else {
      final nextGap = kReviewNodes[stage];
      r.stage = stage + 1;
      r.nextReviewDate = DateUtil.addDays(date, nextGap);
      r.mastered = stage + 1 >= kReviewNodes.length ? 1 : 0;
    }
  }

  /// 当前间隔：优先用“上次复习 → 计划复习”的真实天数
  static int _currentGap(StudyRecord r, int stage) {
    if (r.lastReviewDate != null && r.nextReviewDate != null) {
      final d = DateUtil.diffDays(r.lastReviewDate!, r.nextReviewDate!);
      if (d >= 1) return d;
    }
    final idx = (stage - 1).clamp(0, kReviewNodes.length - 1).toInt();
    return kReviewNodes[idx];
  }

  /// 今天是否到期（严格按日期比较）
  static bool isDue(StudyRecord r, String today) {
    if (r.isMastered) return false;
    final next = r.nextReviewDate;
    if (next == null) return false;
    return next.compareTo(today) <= 0;
  }
}
