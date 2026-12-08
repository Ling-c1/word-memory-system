import 'package:flutter/foundation.dart';

/// 全局配置
class ApiConfig {
  /// 后端地址：
  /// - 默认指向云服务器（公网可访问，手机用移动网络也能用）
  /// - 本地调试可用 --dart-define=API_BASE_URL=http://192.168.1.186:8080/api 覆盖
  ///   （模拟器访问本机用 http://10.0.2.2:8080/api）
  /// - 也可以在登录页右上角「服务器设置」里动态修改，无需重新打包
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://47.97.245.193/api',
  );

  static String _baseUrl = defaultBaseUrl;

  static String get baseUrl => _baseUrl;

  static void setBaseUrl(String url) {
    var v = url.trim();
    if (v.isEmpty) return;
    if (!v.endsWith('/api')) {
      v = v.endsWith('/') ? '${v}api' : '$v/api';
    }
    _baseUrl = v;
    debugPrint('后端地址已切换为 $_baseUrl');
  }
}

/// 艾宾浩斯复习节点（天）——全流程只按自然天计算
const List<int> kReviewNodes = [1, 2, 4, 7, 15, 30];

/// 记忆结果三档
class StudyResult {
  static const int know = 1; // 认识
  static const int vague = 2; // 模糊
  static const int unknown = 3; // 不认识
}

/// 队列模式
class StudyMode {
  static const int reviewFirst = 1; // 复习优先
  static const int newFirst = 2; // 新词优先
}

/// Hive 盒子名
class BoxNames {
  static const meta = 'meta';
  static const books = 'books';
  static const words = 'words';
  static const records = 'records';
  static const settings = 'settings';
  static const pending = 'pending';
  static const dailyLogs = 'daily_logs';

  /// 【生词本模块】生词列表 + 离线待同步操作
  static const notebook = 'notebook';
  static const notebookPending = 'notebook_pending';
}
