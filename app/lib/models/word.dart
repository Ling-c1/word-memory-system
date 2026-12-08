/// 单词模型（与后端 word 表 / 卡片接口字段一一对应）
class Word {
  final int id;
  final int bookId;
  final String word;
  final String phonetic;
  final String meaning;
  final String sentence;
  final String sentenceCn;

  /// 配图地址，可能为空 —— 为空时卡片自动隐藏图片区域
  final String? imageUrl;
  final int sort;

  const Word({
    required this.id,
    required this.bookId,
    required this.word,
    required this.phonetic,
    required this.meaning,
    required this.sentence,
    required this.sentenceCn,
    required this.imageUrl,
    required this.sort,
  });

  bool get hasImage => imageUrl != null && imageUrl!.trim().isNotEmpty;

  factory Word.fromJson(Map<String, dynamic> j) {
    final img = (j['imageUrl'] ?? '').toString().trim();
    return Word(
      id: (j['id'] as num?)?.toInt() ?? 0,
      bookId: (j['bookId'] as num?)?.toInt() ?? 0,
      word: (j['word'] ?? '').toString(),
      phonetic: (j['phonetic'] ?? '').toString(),
      meaning: (j['meaning'] ?? '').toString(),
      sentence: (j['sentence'] ?? '').toString(),
      sentenceCn: (j['sentenceCn'] ?? '').toString(),
      imageUrl: img.isEmpty ? null : img,
      sort: (j['sort'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookId': bookId,
        'word': word,
        'phonetic': phonetic,
        'meaning': meaning,
        'sentence': sentence,
        'sentenceCn': sentenceCn,
        'imageUrl': imageUrl,
        'sort': sort,
      };
}
