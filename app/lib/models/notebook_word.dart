import 'word.dart';

/// 【生词本模块】一条生词（单词快照 + 加入时间 + 生词复习统计）
///
/// 存快照而不是只存 wordId：生词本要能独立展示，
/// 即使对应词本还没缓存到本地、或词本被删掉，列表也不会变成空白。
class NotebookWord {
  final int wordId;
  final int bookId;
  final String word;
  final String phonetic;
  final String meaning;
  final String sentence;
  final String sentenceCn;
  final String? imageUrl;
  final int sort;

  /// 加入生词本的日期 yyyy-MM-dd
  final String addedAt;

  /// 生词复习累计完成次数（A+B 都通过才 +1）
  int reviewCount;

  /// 最近一次生词复习日期
  String? lastReviewDate;

  NotebookWord({
    required this.wordId,
    required this.bookId,
    required this.word,
    required this.phonetic,
    required this.meaning,
    required this.sentence,
    required this.sentenceCn,
    this.imageUrl,
    this.sort = 0,
    required this.addedAt,
    this.reviewCount = 0,
    this.lastReviewDate,
  });

  /// 转回通用 Word，供卡片组件复用
  Word toWord() => Word(
        id: wordId,
        bookId: bookId,
        word: word,
        phonetic: phonetic,
        meaning: meaning,
        sentence: sentence,
        sentenceCn: sentenceCn,
        imageUrl: imageUrl,
        sort: sort,
      );

  factory NotebookWord.fromWord(Word w, {required String addedAt}) => NotebookWord(
        wordId: w.id,
        bookId: w.bookId,
        word: w.word,
        phonetic: w.phonetic,
        meaning: w.meaning,
        sentence: w.sentence,
        sentenceCn: w.sentenceCn,
        imageUrl: w.imageUrl,
        sort: w.sort,
        addedAt: addedAt,
      );

  factory NotebookWord.fromJson(Map<String, dynamic> j) => NotebookWord(
        wordId: (j['wordId'] as num?)?.toInt() ?? 0,
        bookId: (j['bookId'] as num?)?.toInt() ?? 0,
        word: (j['word'] ?? '').toString(),
        phonetic: (j['phonetic'] ?? '').toString(),
        meaning: (j['meaning'] ?? '').toString(),
        sentence: (j['sentence'] ?? '').toString(),
        sentenceCn: (j['sentenceCn'] ?? '').toString(),
        imageUrl: j['imageUrl']?.toString(),
        sort: (j['sort'] as num?)?.toInt() ?? 0,
        addedAt: (j['addedAt'] ?? '').toString(),
        reviewCount: (j['reviewCount'] as num?)?.toInt() ?? 0,
        lastReviewDate: j['lastReviewDate']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'wordId': wordId,
        'bookId': bookId,
        'word': word,
        'phonetic': phonetic,
        'meaning': meaning,
        'sentence': sentence,
        'sentenceCn': sentenceCn,
        'imageUrl': imageUrl,
        'sort': sort,
        'addedAt': addedAt,
        'reviewCount': reviewCount,
        'lastReviewDate': lastReviewDate,
      };
}
