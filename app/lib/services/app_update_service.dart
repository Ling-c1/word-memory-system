import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../core/api_client.dart';

/**
 * ============================================================
 * 【App 版本更新】客户端更新服务
 * ============================================================
 * 流程（启动时执行一次）：
 *   ① 读本机 versionCode（原生 MethodChannel，见 MainActivity.kt）
 *   ② GET /api/app/version?platform=android&code=xx（免登录）
 *   ③ 服务端返回最新版本 → 客户端再比一次 versionCode（双保险）
 *   ④ 有新版本 → 弹更新窗 → 下载 APK → 拉起系统安装器
 *
 * 注意：
 *   · 只有「服务端版本号 > 本机版本号」才会提示，等于或更低一律静默；
 *   · 网络失败不打扰用户（更新检查属于锦上添花，不能阻塞启动）；
 *   · 下载用独立 Dio 实例，不能复用 Api 的 dio（它带 baseUrl 与 token 拦截器，
 *     而下载地址是 Nginx 静态路径的绝对 URL）；
 *   · 下载完比一次文件大小，避免半截包拉起安装器导致「解析包错误」。
 * ============================================================
 */

/// 服务端返回的更新信息
class UpdateInfo {
  final int versionCode;
  final String versionName;
  final String downloadUrl;
  final int fileSize;
  final String changelog;
  final bool forceUpdate;

  const UpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.downloadUrl,
    required this.fileSize,
    required this.changelog,
    required this.forceUpdate,
  });

  /// 解析接口返回；字段缺失时给安全默认值
  static UpdateInfo? fromJson(Map<String, dynamic> j) {
    final hasUpdate = j['hasUpdate'] == true;
    if (!hasUpdate) return null;
    final url = (j['downloadUrl'] ?? '').toString();
    final code = (j['versionCode'] as num?)?.toInt() ?? 0;
    if (url.isEmpty || code <= 0) return null;
    return UpdateInfo(
      versionCode: code,
      versionName: (j['versionName'] ?? '').toString(),
      downloadUrl: url,
      fileSize: (j['fileSize'] as num?)?.toInt() ?? 0,
      changelog: (j['changelog'] ?? '').toString(),
      forceUpdate: j['forceUpdate'] == true,
    );
  }

  /// 更新日志按行拆开（接口用 \n 分隔）
  List<String> get changelogLines => changelog
      .split('\n')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  /// 16.3 MB
  String get sizeText => AppUpdateService.formatSize(fileSize);
}

class AppUpdateService {
  static const _channel = MethodChannel('wordmem/app_update');

  /// 本次启动是否已经查过（只查一次，避免每次进首页都请求）
  static bool _checked = false;

  /// 本机已安装的 versionCode；非 Android / 测试环境返回 0
  static Future<int> installedVersionCode() async {
    try {
      final v = await _channel.invokeMethod<int>('getVersionCode');
      return v ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// 查版本。无更新 / 网络异常都返回 null。
  static Future<UpdateInfo?> check() async {
    final current = await installedVersionCode();
    try {
      final data = await Api.get('/app/version', query: {
        'platform': 'android',
        'code': current,
      });
      _checked = true;
      if (data is! Map) return null;
      final info = UpdateInfo.fromJson(Map<String, dynamic>.from(data));
      // 双保险：服务端说更新、但本机 versionCode 已经不低，就不提示
      if (info == null || info.versionCode <= current) return null;
      return info;
    } on ApiException {
      return null;
    }
  }

  /// 启动时调用：只查一次，有新版就弹窗
  static Future<void> checkOnLaunch() async {
    if (_checked) return;
    try {
      final info = await check();
      if (info != null) _pending.value = info;
    } catch (_) {
      // 更新检查不该影响启动，任何异常都吞掉
    }
  }

  /// 供 UI 监听：检查结果放这里，由首页统一弹窗（避免 service 依赖 BuildContext）
  static final ValueNotifier<UpdateInfo?> _pending = ValueNotifier<UpdateInfo?>(null);
  static ValueNotifier<UpdateInfo?> get pending => _pending;

  /// 弹过窗后清空，防止重复弹
  static void consume() => _pending.value = null;

  /// 手动检查（「我的」页用）：无论是否查过都重新查
  static Future<UpdateInfo?> checkManually() => check();

  /* ==================== 下载 ==================== */

  /// 下载 APK 到应用缓存目录，返回文件
  ///
  /// [onProgress] 回调 0~1，用于更新弹窗里的进度条。
  static Future<File> download(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/word-memory-${info.versionCode}.apk');
    if (await file.exists()) await file.delete();

    final dio = Dio(BaseOptions(
      receiveTimeout: const Duration(minutes: 10),
      connectTimeout: const Duration(seconds: 20),
    ));

    try {
      await dio.download(
        info.downloadUrl,
        file.path,
        deleteOnError: true,
        onReceiveProgress: (received, total) {
          // 服务端没给 Content-Length 时用接口里的 fileSize 兜底
          final all = total > 0 ? total : info.fileSize;
          if (all > 0) onProgress?.call((received / all).clamp(0.0, 1.0));
        },
      );
    } on DioException catch (e) {
      throw ApiException(-1, '下载失败：${e.message ?? '网络异常'}');
    }

    // 完整性校验：文件大小必须对得上，否则安装器会报「解析包错误」
    if (info.fileSize > 0) {
      final len = await file.length();
      if (len != info.fileSize) {
        await file.delete();
        throw ApiException(-1, '安装包不完整（$len / ${info.fileSize} 字节），请重试');
      }
    }
    return file;
  }

  /* ==================== 安装 ==================== */

  /// Android 8+ 是否已允许安装未知来源应用
  static Future<bool> canInstall() async {
    try {
      return await _channel.invokeMethod<bool>('canInstallPackages') ?? true;
    } catch (_) {
      return true;
    }
  }

  /// 跳系统「安装未知应用」授权页
  static Future<void> openInstallPermission() async {
    try {
      await _channel.invokeMethod('openInstallPermission');
    } catch (_) {
      // 低版本系统没有该页面，忽略
    }
  }

  /// 拉起系统安装器（内部走 FileProvider）
  static Future<void> install(String apkPath) async {
    await _channel.invokeMethod('installApk', {'path': apkPath});
  }

  /// 字节数转可读大小
  static String formatSize(int bytes) {
    if (bytes <= 0) return '未知大小';
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(0)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(1)} MB';
  }
}
