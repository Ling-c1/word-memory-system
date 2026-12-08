import '../core/api_client.dart';
import '../core/constants.dart';
import '../db/local_store.dart';
import '../models/study_record.dart';
import '../models/word.dart';
import '../models/word_book.dart';
import 'review_algorithm.dart';

/// 今日队列
class StudyQueue {
  final List<Word> reviewList;
  final List<Word> newList;
  final List<String> order;
  final int dailyNewLimit;
  final int dailyReviewLimit;
  final int studyMode;
  final int todayNewDone;
  final int todayReviewDone;
  final int postponedCount;

  const StudyQueue({
    required this.reviewList,
    required this.newList,
    required this.order,
    required this.dailyNewLimit,
    required this.dailyReviewLimit,
    required this.studyMode,
    required this.todayNewDone,
    required this.todayReviewDone,
    required this.postponedCount,
  });

  /// 按模式拼出的实际学习顺序
  List<Word> get ordered {
    final review = reviewList.map((w) => w).toList();
    final fresh = newList.map((w) => w).toList();
    return order.first == 'new' ? [...fresh, ...review] : [...review, ...fresh];
  }

  int get total => reviewList.length + newList.length;

  bool get isEmpty => total == 0;
}

/// 学习服务：每日队列生成 + 记忆结果提交（本地优先，联网异步同步）
class StudyService {
  /* ============================================================
   * 【首页毛玻璃卡片】首页两个数字的来源
   * ============================================================
   * Learn  ：今日待学新词 = Σ min(每本每日新词上限, 该书未学词数)
   * Review ：今日到期复习总数 = Σ 到期未掌握单词数（含昨天顺延下来的）
   * 只读本地缓存 + 词本列表，不额外请求接口，返回首页后能立即刷新。
   * ============================================================ */
  static HomeSummary homeSummary() {
    final today = DateUtil.today();
    int learn = 0;
    int due = 0;
    int reviewDone = 0;
    int newDone = 0;
    int unlearnedTotal = 0;

    for (final book in LocalStore.books()) {
      final setting = LocalStore.setting(book.id);
      final records = LocalStore.recordsOfBook(book.id);

      // 已学词数取本地记录与服务端统计的较大值，避免任一端滞后导致数字忽大忽小
      final localLearned =
          records.where((r) => r.firstStudyDate != null).length;
      final learned =
          localLearned > book.learnedCount ? localLearned : book.learnedCount;
      final unlearned = book.wordCount - learned;
      if (unlearned > 0) {
        learn += unlearned < setting.dailyNewLimit
            ? unlearned
            : setting.dailyNewLimit;
      }
      // 【今日新学目标】全词库还剩多少没学过的词：目标填得再大也不会超过它
      unlearnedTotal += unlearned > 0 ? unlearned : 0;

      // 到期复习池：本地有学习记录就以本地为准（刚复习完能立刻下降），否则用服务端统计
      if (records.isNotEmpty) {
        due += records.where((r) => ReviewAlgorithm.isDue(r, today)).length;
      } else {
        due += book.dueCount;
      }

      for (final r in records) {
        if (r.lastReviewDate != today) continue;
        if (r.firstStudyDate == today) {
          newDone++;
        } else {
          reviewDone++;
        }
      }
    }

    return HomeSummary(
      learnCount: learn,
      reviewCount: due,
      reviewDoneToday: reviewDone,
      newDoneToday: newDone,
      targetToday: LocalStore.reviewTarget(today),
      // 【今日进度拆分】新学目标（0 = 没设，按各词本每日上限）+ 可学总量
      newTargetToday: LocalStore.newTarget(today),
      newAvailable: unlearnedTotal,
    );
  }

  /* ============================================================
   * 【未复习单词顺延逻辑】全局复习队列
   * ============================================================
   * ① 汇总所有词本的到期单词（next_review_date <= 今天 且未掌握）
   * ② 按"最早到期优先"排序，只取用户今天设定的目标数量（limit）
   * ③ 没被选中的单词**不做任何修改**：next_review_date 仍然 <= 今天，
   *    所以明天再算到期池时它们依旧命中 —— 这就是"顺延到次日"，不丢词、不跳词
   * ④ 已复习的单词由 ReviewAlgorithm.review 正常推进艾宾浩斯天数节点
   * ============================================================ */
  static GlobalQueue buildReviewQueue(int limit) {
    final today = DateUtil.today();
    final rows = <_DueRow>[];

    for (final book in LocalStore.books()) {
      for (final r in LocalStore.recordsOfBook(book.id)) {
        if (!ReviewAlgorithm.isDue(r, today)) continue;
        rows.add(_DueRow(r.wordId, r.bookId, r.nextReviewDate ?? ''));
      }
    }
    // 最早到期的先复习，同等日期按单词ID保证顺序稳定
    rows.sort((a, b) {
      final c = a.nextDate.compareTo(b.nextDate);
      return c != 0 ? c : a.wordId.compareTo(b.wordId);
    });

    final take = limit <= 0 ? const <_DueRow>[] : rows.take(limit).toList();
    final words = <Word>[];
    final bookIdOfWord = <int, int>{};
    for (final row in take) {
      final w = LocalStore.word(row.wordId);
      // 单词还没缓存到本地：跳过出卡，但到期状态不变，明天依旧会命中
      if (w == null) continue;
      words.add(w);
      bookIdOfWord[w.id] = row.bookId;
    }

    return GlobalQueue(
      words: words,
      bookIdOfWord: bookIdOfWord,
      dueTotal: rows.length,
      postponedCount: rows.length - take.length,
    );
  }

  /// 新词队列：还没学过的词
  ///
  /// [bookId] 为空时汇总所有词本（首页 Learn 老入口），
  /// 指定后只取这个词本（首页 Learn 先选词本 → 只背这本书）。
  /// [limit] 是【今日新学目标】设置后传进来的「今天还能学几个」：
  ///   传了就以它为准（覆盖词本自己的每日新词上限），没传才按各词本设置走。
  static GlobalQueue buildNewQueue({int? bookId, int? limit}) {
    final words = <Word>[];
    final bookIdOfWord = <int, int>{};

    final books = bookId == null
        ? LocalStore.books()
        : LocalStore.books().where((b) => b.id == bookId).toList();

    for (final book in books) {
      if (limit != null && words.length >= limit) break;
      final setting = LocalStore.setting(book.id);
      final learned =
          LocalStore.recordsOfBook(book.id).map((r) => r.wordId).toSet();
      final cap = limit == null ? setting.dailyNewLimit : limit - words.length;
      final list = LocalStore.wordsOfBook(book.id)
          .where((w) => !learned.contains(w.id))
          .take(cap)
          .toList();
      for (final w in list) {
        words.add(w);
        bookIdOfWord[w.id] = book.id;
      }
    }

    return GlobalQueue(
      words: words,
      bookIdOfWord: bookIdOfWord,
      dueTotal: words.length,
      postponedCount: 0,
    );
  }

  /* ============================================================
   * 【复习任务弹窗】当日复习目标的读写
   * ============================================================
   * 弹窗里点「开始复习」时调用：先落本地（离线也能回显），
   * 再异步写后端 daily_study_log.target_review_count（失败不阻塞）。
   * ============================================================ */
  static Future<void> saveReviewTarget(int count) async {
    final value = count.clamp(0, 500);
    await LocalStore.setReviewTarget(DateUtil.today(), value);
    try {
      await Api.post('/study/review-target', query: {'count': value});
    } on ApiException {
      // 离线：本地已保存，下次提交学习记录时会带上这个值一起同步
    }
  }

  /// 弹窗默认值：今天填过就用今天的，否则回显上次填的值，都没有则用到期总数
  static int initialReviewTarget(int dueTotal) {
    final today = LocalStore.reviewTarget(DateUtil.today());
    if (today > 0) return today;
    final last = LocalStore.lastReviewTarget;
    if (last > 0) return last;
    return dueTotal > 500 ? 500 : dueTotal;
  }

  /* ============================================================
   * 【今日进度卡 · 新学目标】每日新学多少个词
   * ============================================================
   * 只落本地：新学目标用于①首页进度条分母 ②Learn 队列截断，
   * 后端 daily_study_log 目前没有对应字段，所以不做联网同步。
   * ============================================================ */
  static Future<void> saveNewTarget(int count) async {
    await LocalStore.setNewTarget(DateUtil.today(), count.clamp(0, 500));
  }

  /// 弹窗默认值：今天填过 → 上次填过 → 各词本每日新词上限合计
  static int initialNewTarget(int fallback) {
    final today = LocalStore.newTarget(DateUtil.today());
    if (today > 0) return today;
    final last = LocalStore.lastNewTarget;
    if (last > 0) return last;
    return fallback.clamp(0, 500);
  }

  /* ============================================================
   * 【重点二】每日队列生成（客户端本地版）
   * ============================================================
   * ① 待复习池：next_review_date <= 今天 且未掌握
   * ② 最多取「每日复习上限」个，多出来的不动，明天继续命中（顺延）
   * ③ 新词从未学习过的单词里取「每日新词上限」个
   * ④ 按 复习优先 / 新词优先 决定加载顺序
   * ============================================================ */
  static StudyQueue buildQueue(int bookId) {
    final today = DateUtil.today();
    final setting = LocalStore.setting(bookId);

    // ① 到期复习池
    final allRecords = LocalStore.recordsOfBook(bookId);
    final due = allRecords
        .where((r) => ReviewAlgorithm.isDue(r, today))
        .toList()
      ..sort(
          (a, b) => (a.nextReviewDate ?? '').compareTo(b.nextReviewDate ?? ''));

    // ② 按每日复习上限截断
    final reviewTake = due.take(setting.dailyReviewLimit).toList();

    // ③ 新词池：从未学过的单词
    final learnedIds = allRecords.map((r) => r.wordId).toSet();
    final newWords = LocalStore.wordsOfBook(bookId)
        .where((w) => !learnedIds.contains(w.id))
        .take(setting.dailyNewLimit)
        .toList();

    // 今日完成数
    int newDone = 0;
    int reviewDone = 0;
    for (final r in allRecords) {
      if (r.lastReviewDate != today) continue;
      if (r.firstStudyDate == today) {
        newDone++;
      } else {
        reviewDone++;
      }
    }

    // ④ 组装顺序
    final order = setting.studyMode == StudyMode.newFirst
        ? ['new', 'review']
        : ['review', 'new'];

    return StudyQueue(
      reviewList: reviewTake
          .map((r) => LocalStore.word(r.wordId))
          .whereType<Word>()
          .toList(),
      newList: newWords,
      order: order,
      dailyNewLimit: setting.dailyNewLimit,
      dailyReviewLimit: setting.dailyReviewLimit,
      studyMode: setting.studyMode,
      todayNewDone: newDone,
      todayReviewDone: reviewDone,
      postponedCount: due.length - reviewTake.length,
    );
  }

  /* ============================================================
   * 【重点三】提交记忆结果
   * ============================================================
   * 先写本地（保证离线可用），再写入待同步队列，最后尝试联网提交。
   * 同步失败不丢数据，下次联网自动重试。
   * ============================================================ */
  static Future<SubmitResult> submit(int bookId, int wordId, int result) async {
    final today = DateUtil.today();
    final isNewWord = LocalStore.record(wordId) == null;

    var record = LocalStore.record(wordId);
    bool countedAsNew = false;
    bool countedAsReview = false;

    if (record == null) {
      record = StudyRecord(wordId: wordId, bookId: bookId);
      ReviewAlgorithm.firstStudy(record, result, today);
      countedAsNew = true;
    } else {
      final firstSubmitToday = record.lastReviewDate != today;
      countedAsNew = firstSubmitToday && record.firstStudyDate == today;
      countedAsReview = firstSubmitToday && !countedAsNew;
      ReviewAlgorithm.review(record, result, today);
    }
    await LocalStore.saveRecord(record);

    // 本地每日统计
    final log = LocalStore.dailyLog(today);
    if (countedAsNew) log.newWordCount += 1;
    if (countedAsReview) log.reviewWordCount += 1;
    log.reviewTimes += 1;
    final target = LocalStore.reviewTarget(today);
    if (target > 0) log.targetReviewCount = target;
    await LocalStore.saveDailyLog(log);

    // 待同步队列（后端按同一套规则落库并生成每日学习日志）
    await LocalStore.addPending({
      'bookId': bookId,
      'wordId': wordId,
      'result': result,
      'studyDate': today,
      // 【复习任务弹窗】把今日复习目标随每条记录一起带上，离线补传也不会丢
      'targetReviewCount': LocalStore.reviewTarget(today),
    });

    // 后台静默同步，失败不影响背词
    SyncService.pushPending(silent: true);

    return SubmitResult(
      isNewWord: isNewWord,
      stage: record.stage,
      nextReviewDate: record.nextReviewDate,
      mastered: record.mastered == 1,
    );
  }

  /// 标记今日计划完成（用于后台“完成状态”）
  static Future<void> markFinishedToday() async {
    try {
      await Api.post('/study/finish');
    } on ApiException {
      // 离线忽略，下次同步后补记
    }
  }

  /// 标记熟词 / 取消熟词
  static Future<void> markMastered(
      int bookId, int wordId, bool mastered) async {
    var r = LocalStore.record(wordId);
    r ??= StudyRecord(wordId: wordId, bookId: bookId);
    r.mastered = mastered ? 1 : 0;
    if (!mastered && r.nextReviewDate == null) {
      r.nextReviewDate = DateUtil.addDays(DateUtil.today(), 1);
    }
    await LocalStore.saveRecord(r);
  }

  /// 收藏状态（本地暂存，服务端收藏接口同步）
  static Future<bool> toggleFavorite(int wordId) async {
    final data = await Api.post('/study/favorite/$wordId');
    return data == true;
  }

  /// 手动把单词加入今日复习队列
  static Future<void> addToReviewQueue(int bookId, int wordId) async {
    var r = LocalStore.record(wordId);
    if (r == null) {
      r = StudyRecord(wordId: wordId, bookId: bookId);
    }
    r.nextReviewDate = DateUtil.today();
    r.mastered = 0;
    await LocalStore.saveRecord(r);
    try {
      await Api.post('/study/queue/$wordId');
    } on ApiException {
      // 离线时只写本地，下次同步会重新拉取
    }
  }

  /// 今日看板数据
  static TodayStats todayStats() {
    final today = DateUtil.today();
    final records = LocalStore.allRecords();
    int newDone = 0, reviewDone = 0, dueCount = 0;
    for (final r in records) {
      if (r.lastReviewDate == today) {
        if (r.firstStudyDate == today) {
          newDone++;
        } else {
          reviewDone++;
        }
      }
      if (ReviewAlgorithm.isDue(r, today)) dueCount++;
    }
    final log = LocalStore.dailyLog(today);
    final logs = LocalStore.allDailyLogs();
    return TodayStats(
      newWordDone: newDone,
      reviewDone: reviewDone,
      dueCount: dueCount,
      reviewTimes: log.reviewTimes,
      studyDays: logs.length,
      streakDays: _streak(logs.map((e) => e.date).toSet()),
      totalWords: LocalStore.books().fold(0, (sum, b) => sum + b.wordCount),
      masteredCount: records.where((r) => r.isMastered).length,
    );
  }

  /// 薄弱单词：最近一次标记为“不认识”的单词
  static List<Word> weakWords() {
    final ids = LocalStore.allRecords()
        .where((r) => r.lastResult == StudyResult.unknown)
        .map((r) => r.wordId)
        .toList();
    return ids.map(LocalStore.word).whereType<Word>().toList();
  }

  /* ============================================================
   * 【拼写练习 · 已复习过的词汇】
   * ============================================================
   * 拼写页的数据源，和生词本完全无关：
   *   ① 取全部词本里 reviewCount ≥ 2 的记录 —— firstStudy 时 reviewCount 就是 1，
   *      所以 ≥2 代表「至少完整复习过一次」，正是用户说的"已复习过的词汇"；
   *   ② 最近复习过的排前面，拼写时先碰到刚过完的词，记忆最新鲜；
   *   ③ 只读本地缓存，不写任何学习记录 —— 拼写不推进艾宾浩斯、不计入复习完成数。
   * ============================================================ */
  static List<Word> reviewedWords() {
    final rows = LocalStore.allRecords()
        .where((r) => r.reviewCount >= 2)
        .toList()
      ..sort((a, b) {
        final c = (b.lastReviewDate ?? '').compareTo(a.lastReviewDate ?? '');
        return c != 0 ? c : a.wordId.compareTo(b.wordId);
      });

    final out = <Word>[];
    for (final r in rows) {
      final w = LocalStore.word(r.wordId);
      // 词没缓存到本地就跳过，不影响复习排期
      if (w != null) out.add(w);
    }
    return out;
  }

  static int _streak(Set<String> dates) {
    var cursor = DateTime.now();
    if (!dates.contains(DateUtil.ymd(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (dates.contains(DateUtil.ymd(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// 重置单个词本的学习记录
  static Future<void> resetBook(int bookId) async {
    for (final r in LocalStore.recordsOfBook(bookId)) {
      await LocalStore.saveRecord(
          StudyRecord(wordId: r.wordId, bookId: bookId));
    }
    try {
      await Api.post('/word-books/$bookId/reset');
    } on ApiException {
      // 离线忽略
    }
  }

  /// 重置全部学习记录
  static Future<void> resetAll() async {
    await LocalStore.clearRecords();
    try {
      await Api.post('/study/reset-all');
    } on ApiException {
      // 离线忽略
    }
  }

  /// 拉取某个词本的单词到本地（首次进入时调用）
  /// 分页拉取：单词表可能有 5000+ 条，一次请求拿不全会漏词
  static Future<void> ensureWords(int bookId) async {
    if (LocalStore.hasWords(bookId)) return;
    const pageSize = 1000;
    final all = <Word>[];
    var page = 1;
    while (true) {
      final data = await Api.get('/word-books/$bookId/words',
          query: {'page': page, 'size': pageSize});
      final records = (data['records'] as List?) ?? const [];
      all.addAll(records
          .map((e) => Word.fromJson(Map<String, dynamic>.from(e as Map))));
      final total = (data['total'] as num?)?.toInt() ?? all.length;
      if (records.length < pageSize || all.length >= total || page >= 20) break;
      page++;
    }
    await LocalStore.saveWords(bookId, all);
  }

  /// 首页点 Learn 前调用：把所有可见词本的单词补齐到本地（离线时静默使用已有缓存）
  static Future<void> ensureWordsForAll() async {
    for (final book in LocalStore.books()) {
      try {
        await ensureWords(book.id);
      } on ApiException {
        // 离线：已有缓存的词本照常可用，没缓存的会在此时被跳过
      }
    }
  }

  /// 保存背诵设置：本地立即生效，同时同步到账号
  static Future<void> saveSetting(BookSetting setting) async {
    await LocalStore.saveSetting(setting);
    try {
      await Api.put('/word-books/${setting.bookId}/settings', data: {
        'dailyNewLimit': setting.dailyNewLimit,
        'dailyReviewLimit': setting.dailyReviewLimit,
        'studyMode': setting.studyMode,
      });
    } on ApiException {
      // 离线时设置先保存在本地，下次联网由登录同步覆盖
    }
  }
}

class SubmitResult {
  final bool isNewWord;
  final int stage;
  final String? nextReviewDate;
  final bool mastered;

  const SubmitResult({
    required this.isNewWord,
    required this.stage,
    required this.nextReviewDate,
    required this.mastered,
  });
}

class TodayStats {
  final int newWordDone;
  final int reviewDone;
  final int dueCount;
  final int reviewTimes;
  final int studyDays;
  final int streakDays;
  final int totalWords;
  final int masteredCount;

  const TodayStats({
    required this.newWordDone,
    required this.reviewDone,
    required this.dueCount,
    required this.reviewTimes,
    required this.studyDays,
    required this.streakDays,
    required this.totalWords,
    required this.masteredCount,
  });
}

/// 同步服务：拉取账号数据 + 推送本地待同步记录
class SyncService {
  /// 登录后 / 下拉刷新时全量拉取
  static Future<void> pullAll() async {
    final data = await Api.get('/word-books');
    final books = (data as List)
        .map((e) => WordBook.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    await LocalStore.saveBooks(books);
    for (final b in books) {
      await LocalStore.saveSetting(BookSetting(
        bookId: b.id,
        dailyNewLimit: b.dailyNewLimit,
        dailyReviewLimit: b.dailyReviewLimit,
        studyMode: b.studyMode,
      ));
    }
  }

  /// 推送本地待同步的学习记录
  static Future<int> pushPending({bool silent = false}) async {
    final items = LocalStore.pendingItems();
    if (items.isEmpty) return 0;
    try {
      final payload = items
          .map((e) => {
                'bookId': e['bookId'],
                'wordId': e['wordId'],
                'result': e['result'],
                'studyDate': e['studyDate'],
                'localId': e['localId'],
                // 【复习任务弹窗】离线补传时同样把当天的复习目标带上
                'targetReviewCount': e['targetReviewCount'] ?? 0,
              })
          .toList();
      await Api.post('/study/sync', data: {'items': payload});
      await LocalStore.removePending(
          items.map((e) => e['localId'].toString()).toList());
      return items.length;
    } on ApiException {
      if (!silent) rethrow;
      return 0;
    }
  }

  static int get pendingCount => LocalStore.pendingCount;
}

/* ============================================================
 * 【首页毛玻璃卡片】首页两个数字的快照
 * ============================================================ */
class HomeSummary {
  /// 今日待学新词（按各词本的每日新词上限累加）
  final int learnCount;

  /// 今日到期待复习总数（含昨天没复习完顺延下来的）
  final int reviewCount;

  /// 今日已复习完成（弹窗里只读展示用）
  final int reviewDoneToday;

  /// 今日已新学完成（首页 Learn 进度用）
  final int newDoneToday;

  /// 今日已设置的复习目标（0 表示还没设置过）
  final int targetToday;

  /// 【今日进度拆分】今日新学目标（0 表示没设，按各词本每日新词上限走）
  final int newTargetToday;

  /// 【今日进度拆分】全词库还没学过的词总数（目标上限，也是「学完了」的判据）
  final int newAvailable;

  const HomeSummary({
    required this.learnCount,
    required this.reviewCount,
    required this.reviewDoneToday,
    required this.newDoneToday,
    required this.targetToday,
    this.newTargetToday = 0,
    this.newAvailable = 0,
  });

  bool get isEmpty => learnCount == 0 && reviewCount == 0;

  /// 【今日进度拆分】新学进度分母
  /// 设过目标 → 目标（但不超过「已学 + 可学」）；没设 → 已学 + 各词本今日可学
  int get newTargetDenominator {
    if (newTargetToday > 0) {
      final cap = newDoneToday + newAvailable;
      return newTargetToday < cap ? newTargetToday : cap;
    }
    return newDoneToday + learnCount;
  }

  /// 【今日进度拆分】新学进度 0~1
  double get newProgress {
    final d = newTargetDenominator;
    if (d <= 0) return 0;
    return (newDoneToday / d).clamp(0.0, 1.0);
  }

  /// Learn 卡片显示的数字：设了今日目标 → 目标还剩多少；没设 → 各词本上限合计
  int get learnRemaining {
    if (newTargetToday <= 0) return learnCount;
    final left = newTargetToday - newDoneToday;
    if (left <= 0) return 0;
    return left < newAvailable ? left : newAvailable;
  }

  /// 复习进度分母：设过目标用目标，否则用「已复习 + 到期」
  int get reviewTargetDenominator {
    if (targetToday > 0) return targetToday;
    return reviewCount + reviewDoneToday;
  }

  /// 复习进度 0~1
  double get reviewProgress {
    final d = reviewTargetDenominator;
    if (d <= 0) return 0;
    return (reviewDoneToday / d).clamp(0.0, 1.0);
  }
}

/// 跨词本队列（首页 Learn / Review 进入时使用）
class GlobalQueue {
  final List<Word> words;

  /// 每个单词属于哪个词本 —— 提交学习记录时要用
  final Map<int, int> bookIdOfWord;

  /// 到期池总数（Review 卡片展示用）
  final int dueTotal;

  /// 本次因为超出目标而顺延到明天的数量
  final int postponedCount;

  const GlobalQueue({
    required this.words,
    required this.bookIdOfWord,
    required this.dueTotal,
    required this.postponedCount,
  });

  bool get isEmpty => words.isEmpty;
}

/// 内部：一条到期记录（只保留排序和定位需要的字段）
class _DueRow {
  final int wordId;
  final int bookId;
  final String nextDate;

  const _DueRow(this.wordId, this.bookId, this.nextDate);
}
