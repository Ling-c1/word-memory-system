/// 词本模型：type=1 官方公共词本，type=2 用户自定义私有词本
class WordBook {
  final int id;
  final String name;
  final int type;
  final String tag;
  final String description;
  final int wordCount;
  final int learnedCount;
  final int masteredCount;
  final int dueCount;
  final int dailyNewLimit;
  final int dailyReviewLimit;
  final int studyMode;

  const WordBook({
    required this.id,
    required this.name,
    required this.type,
    required this.tag,
    required this.description,
    required this.wordCount,
    required this.learnedCount,
    required this.masteredCount,
    required this.dueCount,
    required this.dailyNewLimit,
    required this.dailyReviewLimit,
    required this.studyMode,
  });

  bool get isOfficial => type == 1;

  double get progress => wordCount == 0 ? 0 : learnedCount / wordCount;

  factory WordBook.fromJson(Map<String, dynamic> j) => WordBook(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: (j['name'] ?? '未命名词本').toString(),
        type: (j['type'] as num?)?.toInt() ?? 2,
        tag: (j['tag'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        wordCount: (j['wordCount'] as num?)?.toInt() ?? 0,
        learnedCount: (j['learnedCount'] as num?)?.toInt() ?? 0,
        masteredCount: (j['masteredCount'] as num?)?.toInt() ?? 0,
        dueCount: (j['dueCount'] as num?)?.toInt() ?? 0,
        dailyNewLimit: (j['dailyNewLimit'] as num?)?.toInt() ?? 20,
        dailyReviewLimit: (j['dailyReviewLimit'] as num?)?.toInt() ?? 100,
        studyMode: (j['studyMode'] as num?)?.toInt() ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'tag': tag,
        'description': description,
        'wordCount': wordCount,
        'learnedCount': learnedCount,
        'masteredCount': masteredCount,
        'dueCount': dueCount,
        'dailyNewLimit': dailyNewLimit,
        'dailyReviewLimit': dailyReviewLimit,
        'studyMode': studyMode,
      };

  WordBook copyWith({
    int? wordCount,
    int? learnedCount,
    int? masteredCount,
    int? dueCount,
    int? dailyNewLimit,
    int? dailyReviewLimit,
    int? studyMode,
    String? name,
  }) =>
      WordBook(
        id: id,
        name: name ?? this.name,
        type: type,
        tag: tag,
        description: description,
        wordCount: wordCount ?? this.wordCount,
        learnedCount: learnedCount ?? this.learnedCount,
        masteredCount: masteredCount ?? this.masteredCount,
        dueCount: dueCount ?? this.dueCount,
        dailyNewLimit: dailyNewLimit ?? this.dailyNewLimit,
        dailyReviewLimit: dailyReviewLimit ?? this.dailyReviewLimit,
        studyMode: studyMode ?? this.studyMode,
      );
}

/// 词本背诵设置
class BookSetting {
  final int bookId;
  final int dailyNewLimit;
  final int dailyReviewLimit;
  final int studyMode;

  const BookSetting({
    required this.bookId,
    this.dailyNewLimit = 20,
    this.dailyReviewLimit = 100,
    this.studyMode = 1,
  });

  factory BookSetting.fromJson(Map<String, dynamic> j) => BookSetting(
        bookId: (j['bookId'] as num?)?.toInt() ?? 0,
        dailyNewLimit: (j['dailyNewLimit'] as num?)?.toInt() ?? 20,
        dailyReviewLimit: (j['dailyReviewLimit'] as num?)?.toInt() ?? 100,
        studyMode: (j['studyMode'] as num?)?.toInt() ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'bookId': bookId,
        'dailyNewLimit': dailyNewLimit,
        'dailyReviewLimit': dailyReviewLimit,
        'studyMode': studyMode,
      };
}
