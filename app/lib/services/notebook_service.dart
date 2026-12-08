import '../core/api_client.dart';
import '../db/local_store.dart';
import '../models/notebook_word.dart';
import '../models/word.dart';
import 'review_algorithm.dart';

/**
 * ============================================================
 * 【生词本模块】客户端服务（本地优先）
 * ============================================================
 * · 加入 / 移出生词本：先写本地（离线也能用），再异步同步后端，
 *   失败的操作留在 notebook_pending 队列里，下次联网自动补传；
 * · 生词本**完全独立**于每日复习池：加入生词不会改变艾宾浩斯排期，
 *   也不会让这个词自动出现在首页 Review 里；
 * · 生词复习只有用户手动点「开始生词复习」才会发起，
 *   复习流程复用同一套 A/B 双阶段状态机（见 services/ab_scheduler.dart）；
 * · 当天新增的生词数会累加到本地每日统计，并随学习记录同步到后台日志。
 * ============================================================
 */
class NotebookService {
  /// 全部生词（按加入时间倒序）
  static List<NotebookWord> all() => LocalStore.notebookAll();

  /// 全部生词 ID（卡片星标状态查询）
  static Set<int> ids() => LocalStore.notebookIds();

  static bool contains(int wordId) => LocalStore.notebookHas(wordId);

  static int get count => LocalStore.notebookIds().length;

  /// 今天新增的生词数（本地统计）
  static int todayAdded() => LocalStore.dailyLog(DateUtil.today()).newNotebookCount;

  /// 加入生词本
  static Future<void> add(Word word) async {
    if (LocalStore.notebookHas(word.id)) return;
    final today = DateUtil.today();
    await LocalStore.notebookPut(NotebookWord.fromWord(word, addedAt: today));

    // 每日日志：当天新增生词数 +1（后台「新增生词」列的数据来源）
    final log = LocalStore.dailyLog(today);
    log.newNotebookCount += 1;
    await LocalStore.saveDailyLog(log);

    await LocalStore.addNotebookPending(word.id, 'add', today);
    await flush();
  }

  /// 移出生词本
  static Future<void> remove(int wordId) async {
    if (!LocalStore.notebookHas(wordId)) return;
    await LocalStore.notebookRemove(wordId);
    await LocalStore.addNotebookPending(wordId, 'remove', DateUtil.today());
    await flush();
  }

  /// 切换星标，返回切换后的状态（true = 已加入生词本）
  static Future<bool> toggle(Word word) async {
    if (LocalStore.notebookHas(word.id)) {
      await remove(word.id);
      return false;
    }
    await add(word);
    return true;
  }

  /// 生词复习 A+B 都通过后打卡（只记生词自己的复习次数，不动艾宾浩斯）
  static Future<void> markReviewed(int wordId) async {
    await LocalStore.notebookMarkReviewed(wordId, DateUtil.today());
    try {
      await Api.post('/notebook/$wordId/reviewed');
    } on ApiException {
      // 离线：本地已记，联网后下次打开生词本会重新拉取服务端数据
    }
  }

  /// 补传离线的加入 / 移出操作
  static Future<void> flush() async {
    final ops = LocalStore.notebookPendingItems();
    if (ops.isEmpty) return;
    try {
      for (final op in ops) {
        final wordId = (op['wordId'] as num?)?.toInt() ?? 0;
        if (wordId <= 0) continue;
        if ('${op['action']}' == 'remove') {
          await Api.delete('/notebook/$wordId');
        } else {
          await Api.post('/notebook/$wordId');
        }
        await LocalStore.removeNotebookPending(wordId);
      }
    } on ApiException {
      // 离线：操作保留在队列里，下次进生词本或提交学习记录时再补
    }
  }

  /// 从服务端拉取生词本并覆盖本地（换设备 / 重装后恢复）
  ///
  /// 有未同步的本地操作时先补传；补传仍失败就直接返回，
  /// 避免「服务端旧数据把本地刚加的生词覆盖掉」。
  static Future<void> refresh() async {
    if (LocalStore.notebookPendingCount > 0) {
      await flush();
      if (LocalStore.notebookPendingCount > 0) return;
    }
    try {
      final data = await Api.get('/notebook');
      final list = (data as List).map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        final w = Word.fromJson(m);
        return NotebookWord(
          wordId: w.id,
          bookId: w.bookId,
          word: w.word,
          phonetic: w.phonetic,
          meaning: w.meaning,
          sentence: w.sentence,
          sentenceCn: w.sentenceCn,
          imageUrl: w.imageUrl,
          sort: w.sort,
          // 服务端不存「加入时间」，用最近一次生词复习日期兜底，缺失就按今天算
          addedAt: (m['notebookLastReviewDate'] ?? '').toString().isNotEmpty
              ? m['notebookLastReviewDate'].toString()
              : DateUtil.today(),
          reviewCount: (m['notebookReviewCount'] as num?)?.toInt() ?? 0,
          lastReviewDate: m['notebookLastReviewDate']?.toString(),
        );
      }).toList();
      await LocalStore.notebookReplaceAll(list);
    } on ApiException {
      // 离线：继续用本地缓存
    }
  }
}
