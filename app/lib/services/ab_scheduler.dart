import '../models/word.dart';

/**
 * ============================================================
 * 【AB 间隔调度】复习状态机（客户端）
 * ============================================================
 * 复习拆成两个阶段，同一张卡片必须两阶段都通过才算完成：
 *
 *   A 阶段：英 → 中（看英文，判断认不认识）
 *   B 阶段：中 → 英（看中文释义，回忆英文）
 *
 * 规则（严格按产品定义实现）：
 *   ① 取词先跑 A；
 *   ② A 选「认识」 → 打上 A 已通过标记，卡片回到**队尾**，
 *      中间必然穿插其它单词，不会紧接着考 B；
 *   ③ A 选「不认识」 → 清空标记，回队尾，下次重走 A；
 *   ④ 再次抽到带 A 标记的卡片 → 跑 B；
 *   ⑤ B 选「认识」 → 双阶段通关，卡片**出队**，
 *      由调用方走艾宾浩斯更新复习日期，并计入「已完成」；
 *   ⑥ B 选「不认识」 → 清空 A 标记，回队尾，下次从 A 重新开始。
 *
 * 关键约定：
 *   · `completed`（已完成）只在 B 通过时 +1 —— 「仅 A 通过」不计入已复习数量；
 *   · 只有 B 通过才会调用艾宾浩斯，A 阶段的任何结果都不改复习日期；
 *   · A 已通过标记是**会话内**状态，退出背词页即丢弃（不改动任何持久化数据，
 *     所以不会影响每日复习池与顺延逻辑）。
 * ============================================================
 */

/// 复习阶段：A 英→中 / B 中→英
enum AbPhase {
  a,
  b;

  /// 界面上的阶段标题
  String get title => this == AbPhase.a ? 'A · 英 → 中' : 'B · 中 → 英';

  /// 该阶段正面要展示的内容提示
  String get hint => this == AbPhase.a ? '这个词认识吗？' : '回忆起它的英文了吗？';
}

/// 会话内一张卡片的 AB 状态
class AbCard {
  final Word word;

  /// 所属词本（跨词本队列时每张卡可能不同）
  final int bookId;

  /// 本次是否为「新词」（第一次学，B 通过后才建立艾宾浩斯记录）
  final bool isNewWord;

  /// 下一轮该跑的阶段
  AbPhase phase;

  /// A 阶段是否已通过（B 失败时会被清空）
  bool aPassed;

  /// A+B 是否都已通过（通过后即可出队）
  bool done;

  /// 被抽到的次数（含失败重来，仅用于展示）
  int attempts;

  AbCard({
    required this.word,
    required this.bookId,
    this.isNewWord = false,
    this.phase = AbPhase.a,
    this.aPassed = false,
    this.done = false,
    this.attempts = 0,
  });
}

/// 一次答题的结果（供页面做动效与统计）
class AbOutcome {
  /// 本次执行的是哪个阶段
  final AbPhase phase;

  /// 本次选择：认识 / 不认识
  final bool known;

  /// 本次之后 A 阶段是否已通过
  final bool aPassed;

  /// A+B 双阶段是否全部通过（本次出队）
  final bool passedBoth;

  final AbCard card;

  const AbOutcome({
    required this.phase,
    required this.known,
    required this.aPassed,
    required this.passedBoth,
    required this.card,
  });
}

/// 一次背词会话的 AB 队列
class AbSession {
  final List<AbCard> _queue;

  /// 本次会话的卡片总数（用于进度条，不随重复抽词变化）
  final int totalCards;

  int _completed = 0;
  bool _answered = false;

  AbSession(List<AbCard> cards)
      : _queue = List<AbCard>.of(cards),
        totalCards = cards.length;

  /// 便捷构造：把一批单词包成 A 阶段的卡片
  factory AbSession.fromWords(
    List<Word> words, {
    Map<int, int>? bookIdOfWord,
    Set<int>? newWordIds,
  }) {
    return AbSession(words
        .map((w) => AbCard(
              word: w,
              bookId: bookIdOfWord?[w.id] ?? w.bookId,
              isNewWord: newWordIds?.contains(w.id) ?? false,
            ))
        .toList());
  }

  /// 当前展示 / 待作答的卡片（答完还没 commit 时仍然是它）
  AbCard? get current => _queue.isEmpty ? null : _queue.first;

  /// 队列里还剩多少张卡片没通关（含已答完但尚未切走的当前卡）
  int get remaining => _queue.length;

  /// 双阶段通关数（只有 B 通过才 +1）
  int get completed => _completed;

  /// 本次会话总卡片数
  int get total => totalCards;

  /// 进度 0~1
  double get progress => totalCards == 0 ? 1 : (_completed / totalCards).clamp(0.0, 1.0);

  /// 是否全部通关
  bool get finished => _queue.isEmpty;

  /// 当前是否处于「已作答、等翻转看完再切词」的状态
  bool get answered => _answered;

  /// 提交一次答案。
  ///
  /// 注意：这里**不会**立刻把卡片移出队首，需要页面在翻卡展示完答案后
  /// 调用 [commit] 才真正「回队尾 / 出队」—— 否则答案卡片会瞬间变成下一词。
  AbOutcome answer({required bool known}) {
    final card = _queue.first;
    final phase = card.phase;
    card.attempts += 1;

    bool passedBoth = false;
    if (phase == AbPhase.a) {
      if (known) {
        // A 通过：打标记，下一轮抽到时跑 B
        card.aPassed = true;
        card.phase = AbPhase.b;
      } else {
        // A 不认识：清空标记，下次重走 A
        card.aPassed = false;
        card.phase = AbPhase.a;
      }
    } else {
      if (known) {
        // B 通过：双阶段通关，出队 + 计入已完成
        card.aPassed = true;
        card.done = true;
        passedBoth = true;
        _completed += 1;
      } else {
        // B 不认识：清空 A 标记，从 A 重新开始
        card.aPassed = false;
        card.phase = AbPhase.a;
      }
    }
    _answered = true;
    return AbOutcome(
      phase: phase,
      known: known,
      aPassed: card.aPassed,
      passedBoth: passedBoth,
      card: card,
    );
  }

  /// 把刚作答的卡片真正挪走：通关的**出队**，没通关的**回队尾**（穿插其它单词）
  void commit() {
    if (!_answered || _queue.isEmpty) return;
    final card = _queue.removeAt(0);
    if (!card.done) _queue.add(card);
    _answered = false;
  }
}
