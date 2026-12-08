import 'package:hive_flutter/hive_flutter.dart';

import '../core/constants.dart';
import '../models/notebook_word.dart';
import '../models/study_record.dart';
import '../models/word.dart';
import '../models/word_book.dart';

/// 本地存储（Hive）：单词库、词本、学习进度、待同步队列、今日统计
/// 设计原则：先写本地，再异步同步后端；离线时一切功能可用。
class LocalStore {
  static late Box<dynamic> _meta;
  static late Box<dynamic> _books;
  static late Box<dynamic> _words;
  static late Box<dynamic> _records;
  static late Box<dynamic> _settings;
  static late Box<dynamic> _pending;
  static late Box<dynamic> _dailyLogs;
  static late Box<dynamic> _notebook;
  static late Box<dynamic> _notebookPending;

  static Future<void> init() async {
    await Hive.initFlutter();
    _meta = await Hive.openBox(BoxNames.meta);
    _books = await Hive.openBox(BoxNames.books);
    _words = await Hive.openBox(BoxNames.words);
    _records = await Hive.openBox(BoxNames.records);
    _settings = await Hive.openBox(BoxNames.settings);
    _pending = await Hive.openBox(BoxNames.pending);
    _dailyLogs = await Hive.openBox(BoxNames.dailyLogs);
    _notebook = await Hive.openBox(BoxNames.notebook);
    _notebookPending = await Hive.openBox(BoxNames.notebookPending);
  }

  /* ==================== 登录态 ==================== */

  static String? get token => _meta.get('token') as String?;

  static int get userId => (_meta.get('userId') as num?)?.toInt() ?? 0;

  static String get nickname => (_meta.get('nickname') ?? '同学').toString();

  static String get phone => (_meta.get('phone') ?? '').toString();

  static bool get isLogin => token != null && token!.isNotEmpty;

  static bool get darkMode => (_meta.get('darkMode') as bool?) ?? false;

  static Future<void> setDarkMode(bool value) => _meta.put('darkMode', value);

  /// 【跟随系统深浅模式】
  ///
  /// 没存过该键时按「是否存过 darkMode」推断：
  ///   · 老用户手动拨过深色开关 → 继续尊重手动选择（默认 false）；
  ///   · 全新安装从未选过 → 默认跟随手机系统。
  static bool get followSystem =>
      (_meta.get('followSystem') as bool?) ?? !_meta.containsKey('darkMode');

  static Future<void> setFollowSystem(bool value) =>
      _meta.put('followSystem', value);

  /// 【在线发音】口音：1 = 英音，2 = 美音（默认美音，考研词库更常用）
  static int get audioAccent => (_meta.get('audioAccent') as int?) ?? 2;

  static Future<void> setAudioAccent(int value) =>
      _meta.put('audioAccent', value);

  /// 【在线发音】是否优先用在线词典真人发音（关闭后回退系统 TTS）
  static bool get audioOnline => (_meta.get('audioOnline') as bool?) ?? true;

  static Future<void> setAudioOnline(bool value) =>
      _meta.put('audioOnline', value);

  /// 后端地址（真机部署时用户手动填写的服务器地址，持久化后重启仍然生效）
  static String get serverUrl => (_meta.get('serverUrl') ?? '').toString();

  static Future<void> setServerUrl(String url) => _meta.put('serverUrl', url);

  /// 是否已同意《用户协议》与《隐私政策》（应用商店合规要求：首次启动必须明示同意）
  static bool get hasConsent => (_meta.get('privacyConsent') as bool?) ?? false;

  static String get consentVersion =>
      (_meta.get('privacyConsentVersion') ?? '').toString();

  static Future<void> setConsent(String version) async {
    await _meta.put('privacyConsent', true);
    await _meta.put('privacyConsentVersion', version);
    await _meta.put('privacyConsentAt', DateTime.now().toIso8601String());
  }

  static Future<void> clearConsent() => _meta.delete('privacyConsent');

  /// 登录信息落库；切换账号时清空上一个账号的本地学习数据
  static Future<void> saveLogin(Map<String, dynamic> data) async {
    final newUserId = (data['userId'] as num?)?.toInt() ?? 0;
    if (userId != 0 && userId != newUserId) {
      await clearStudyData();
    }
    await _meta.put('token', data['token']);
    await _meta.put('userId', newUserId);
    await _meta.put('nickname', data['nickname'] ?? '');
    await _meta.put('phone', data['phone'] ?? '');
  }

  static Future<void> clearLogin() async {
    await _meta.delete('token');
    await _meta.delete('userId');
  }

  static Future<void> clearStudyData() async {
    await _books.clear();
    await _words.clear();
    await _records.clear();
    await _settings.clear();
    await _pending.clear();
    await _dailyLogs.clear();
    await _notebook.clear();
    await _notebookPending.clear();
  }

  /* ==================== 【复习任务弹窗】每日复习目标 ==================== */

  /// 某天设置的复习目标（0 表示当天没设置过）
  static int reviewTarget(String date) =>
      (_meta.get('reviewTarget:$date') as num?)?.toInt() ?? 0;

  /// 保存某天的复习目标，同时记住"上次填过的值"，供第二天默认回显
  static Future<void> setReviewTarget(String date, int count) async {
    await _meta.put('reviewTarget:$date', count);
    await _meta.put('reviewTargetLast', count);
  }

  /// 上一次填写的复习目标（跨天回显用）
  static int get lastReviewTarget =>
      (_meta.get('reviewTargetLast') as num?)?.toInt() ?? 0;

  /* ==================== 【今日进度卡】每日新学目标 ==================== */

  /// 某天设置的新学目标（0 表示当天没设置过，此时按各词本的每日上限走）
  static int newTarget(String date) =>
      (_meta.get('newTarget:$date') as num?)?.toInt() ?? 0;

  /// 保存某天的新学目标，同时记住"上次填过的值"，供第二天默认回显
  static Future<void> setNewTarget(String date, int count) async {
    await _meta.put('newTarget:$date', count);
    await _meta.put('newTargetLast', count);
  }

  /// 上一次填写的新学目标（跨天回显用）
  static int get lastNewTarget =>
      (_meta.get('newTargetLast') as num?)?.toInt() ?? 0;

  /* ==================== 词本 ==================== */

  static Future<void> saveBooks(List<WordBook> books) async {
    await _books.clear();
    for (final b in books) {
      await _books.put(b.id.toString(), b.toJson());
    }
  }

  static Future<void> saveBook(WordBook book) =>
      _books.put(book.id.toString(), book.toJson());

  static List<WordBook> books() {
    final list = _books.values
        .map((e) => WordBook.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    // 官方词本排在前面
    list.sort((a, b) {
      if (a.isOfficial != b.isOfficial) return a.isOfficial ? -1 : 1;
      return a.id.compareTo(b.id);
    });
    return list;
  }

  static WordBook? book(int id) {
    final v = _books.get(id.toString());
    if (v == null) return null;
    return WordBook.fromJson(Map<String, dynamic>.from(v as Map));
  }

  static Future<void> deleteBook(int id) async {
    await _books.delete(id.toString());
    final keys =
        _words.keys.where((k) => k.toString().startsWith('$id|')).toList();
    await _words.deleteAll(keys);
    final rkeys = _records.keys
        .where((k) => (_records.get(k) as Map?)?['bookId'] == id)
        .toList();
    await _records.deleteAll(rkeys);
    await _settings.delete(id.toString());
  }

  /* ==================== 单词 ==================== */

  static Future<void> saveWords(int bookId, List<Word> words) async {
    final oldKeys =
        _words.keys.where((k) => k.toString().startsWith('$bookId|')).toList();
    await _words.deleteAll(oldKeys);
    final map = {for (final w in words) '$bookId|${w.id}': w.toJson()};
    await _words.putAll(map);
  }

  static List<Word> wordsOfBook(int bookId) {
    final prefix = '$bookId|';
    final list = <Word>[];
    for (final k in _words.keys) {
      if (k.toString().startsWith(prefix)) {
        final v = _words.get(k);
        if (v is Map) {
          list.add(Word.fromJson(Map<String, dynamic>.from(v)));
        }
      }
    }
    list.sort((a, b) => a.sort.compareTo(b.sort));
    return list;
  }

  static bool hasWords(int bookId) =>
      _words.keys.any((k) => k.toString().startsWith('$bookId|'));

  static Word? word(int wordId) {
    for (final k in _words.keys) {
      if (k.toString().endsWith('|$wordId')) {
        final v = _words.get(k);
        if (v is Map) return Word.fromJson(Map<String, dynamic>.from(v));
      }
    }
    return null;
  }

  /* ==================== 学习记录 ==================== */

  static StudyRecord? record(int wordId) {
    final v = _records.get(wordId.toString());
    if (v == null) return null;
    return StudyRecord.fromJson(Map<String, dynamic>.from(v as Map));
  }

  static Future<void> saveRecord(StudyRecord r) =>
      _records.put(r.wordId.toString(), r.toJson());

  static List<StudyRecord> recordsOfBook(int bookId) {
    final list = <StudyRecord>[];
    for (final v in _records.values) {
      if (v is Map && (v['bookId'] as num?)?.toInt() == bookId) {
        list.add(StudyRecord.fromJson(Map<String, dynamic>.from(v)));
      }
    }
    return list;
  }

  static List<StudyRecord> allRecords() => _records.values
      .whereType<Map>()
      .map((e) => StudyRecord.fromJson(Map<String, dynamic>.from(e)))
      .toList();

  static Future<void> clearRecords() => _records.clear();

  /* ==================== 【生词本模块】生词列表 ==================== */

  /// 全部生词（按加入时间倒序，最新的在最前）
  static List<NotebookWord> notebookAll() {
    final list = _notebook.values
        .whereType<Map>()
        .map((e) => NotebookWord.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    list.sort((a, b) {
      final c = b.addedAt.compareTo(a.addedAt);
      return c != 0 ? c : b.wordId.compareTo(a.wordId);
    });
    return list;
  }

  /// 全部生词的 wordId 集合（卡片星标状态查询用）
  static Set<int> notebookIds() => _notebook.keys
      .map((k) => int.tryParse(k.toString()))
      .whereType<int>()
      .toSet();

  static bool notebookHas(int wordId) =>
      _notebook.containsKey(wordId.toString());

  static NotebookWord? notebookItem(int wordId) {
    final v = _notebook.get(wordId.toString());
    if (v is! Map) return null;
    return NotebookWord.fromJson(Map<String, dynamic>.from(v));
  }

  static Future<void> notebookPut(NotebookWord item) =>
      _notebook.put(item.wordId.toString(), item.toJson());

  static Future<void> notebookRemove(int wordId) =>
      _notebook.delete(wordId.toString());

  /// 生词复习 A+B 通过后 +1
  static Future<void> notebookMarkReviewed(int wordId, String date) async {
    final item = notebookItem(wordId);
    if (item == null) return;
    item.reviewCount += 1;
    item.lastReviewDate = date;
    await notebookPut(item);
  }

  /// 用服务端数据覆盖本地（登录 / 进入生词本页时同步）
  static Future<void> notebookReplaceAll(List<NotebookWord> list) async {
    await _notebook.clear();
    final map = {for (final n in list) n.wordId.toString(): n.toJson()};
    await _notebook.putAll(map);
  }

  /* -------- 离线待同步的操作（每个单词只保留最后一次动作） -------- */

  static Future<void> addNotebookPending(
          int wordId, String action, String date) =>
      // key 用 wordId：先加后删 / 先删后加都能自然合并成最后一次动作
      _notebookPending.put(wordId.toString(), {
        'wordId': wordId,
        'action': action, // add / remove
        'date': date,
      });

  static List<Map<String, dynamic>> notebookPendingItems() =>
      _notebookPending.values
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  static int get notebookPendingCount => _notebookPending.length;

  static Future<void> removeNotebookPending(int wordId) =>
      _notebookPending.delete(wordId.toString());

  /* ==================== 词本设置 ==================== */

  static BookSetting setting(int bookId) {
    final v = _settings.get(bookId.toString());
    if (v == null) return BookSetting(bookId: bookId);
    return BookSetting.fromJson(Map<String, dynamic>.from(v as Map));
  }

  static Future<void> saveSetting(BookSetting s) =>
      _settings.put(s.bookId.toString(), s.toJson());

  /* ==================== 待同步队列 ==================== */

  /// 每次提交记忆结果都先写这里，联网后统一提交后端
  static Future<void> addPending(Map<String, dynamic> item) async {
    final key = DateTime.now().microsecondsSinceEpoch.toString();
    item['localId'] = key;
    await _pending.put(key, item);
  }

  static List<Map<String, dynamic>> pendingItems() => _pending.values
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();

  static int get pendingCount => _pending.length;

  static Future<void> removePending(List<String> localIds) async {
    await _pending.deleteAll(localIds);
  }

  /* ==================== 本地每日统计 ==================== */

  static DailyLog dailyLog(String date) {
    final v = _dailyLogs.get(date);
    if (v == null) return DailyLog(date: date);
    return DailyLog.fromJson(Map<String, dynamic>.from(v as Map));
  }

  static Future<void> saveDailyLog(DailyLog log) =>
      _dailyLogs.put(log.date, log.toJson());

  static List<DailyLog> allDailyLogs() => _dailyLogs.values
      .whereType<Map>()
      .map((e) => DailyLog.fromJson(Map<String, dynamic>.from(e)))
      .toList();

  static String get todayStr {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }
}
