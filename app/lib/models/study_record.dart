/// 用户单词学习记录（本地缓存 + 同步后端）
/// 所有日期都是 yyyy-MM-dd 字符串，保证“只按天”计算，不含时分秒
class StudyRecord {
  final int wordId;
  final int bookId;
  String? firstStudyDate;
  String? lastReviewDate;
  String? nextReviewDate;
  int stage;
  int reviewCount;
  int mastered;
  int? lastResult;

  StudyRecord({
    required this.wordId,
    required this.bookId,
    this.firstStudyDate,
    this.lastReviewDate,
    this.nextReviewDate,
    this.stage = 0,
    this.reviewCount = 0,
    this.mastered = 0,
    this.lastResult,
  });

  bool get isMastered => mastered == 1;

  factory StudyRecord.fromJson(Map<String, dynamic> j) => StudyRecord(
        wordId: (j['wordId'] as num?)?.toInt() ?? 0,
        bookId: (j['bookId'] as num?)?.toInt() ?? 0,
        firstStudyDate: j['firstStudyDate']?.toString(),
        lastReviewDate: j['lastReviewDate']?.toString(),
        nextReviewDate: j['nextReviewDate']?.toString(),
        stage: (j['stage'] as num?)?.toInt() ?? 0,
        reviewCount: (j['reviewCount'] as num?)?.toInt() ?? 0,
        mastered: (j['mastered'] as num?)?.toInt() ?? 0,
        lastResult: (j['lastResult'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {
        'wordId': wordId,
        'bookId': bookId,
        'firstStudyDate': firstStudyDate,
        'lastReviewDate': lastReviewDate,
        'nextReviewDate': nextReviewDate,
        'stage': stage,
        'reviewCount': reviewCount,
        'mastered': mastered,
        'lastResult': lastResult,
      };
}

/// 本地每日统计（用于离线时的今日看板与打卡日历）
class DailyLog {
  final String date;
  int newWordCount;
  int reviewWordCount;
  int reviewTimes;

  /// 当日设置的复习目标（首页 Review 弹窗填写），0 表示未设置
  int targetReviewCount;

  /// 【生词本模块】当日新增生词数
  int newNotebookCount;

  DailyLog({
    required this.date,
    this.newWordCount = 0,
    this.reviewWordCount = 0,
    this.reviewTimes = 0,
    this.targetReviewCount = 0,
    this.newNotebookCount = 0,
  });

  factory DailyLog.fromJson(Map<String, dynamic> j) => DailyLog(
        date: (j['date'] ?? '').toString(),
        newWordCount: (j['newWordCount'] as num?)?.toInt() ?? 0,
        reviewWordCount: (j['reviewWordCount'] as num?)?.toInt() ?? 0,
        reviewTimes: (j['reviewTimes'] as num?)?.toInt() ?? 0,
        targetReviewCount: (j['targetReviewCount'] as num?)?.toInt() ?? 0,
        newNotebookCount: (j['newNotebookCount'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'date': date,
        'newWordCount': newWordCount,
        'reviewWordCount': reviewWordCount,
        'reviewTimes': reviewTimes,
        'targetReviewCount': targetReviewCount,
        'newNotebookCount': newNotebookCount,
      };
}
