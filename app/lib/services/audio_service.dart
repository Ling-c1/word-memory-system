import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../db/local_store.dart';
import 'tts_service.dart';

/// 【在线发音】方案①：在线词典 API
/// ------------------------------------------------------------------
/// 链路（三层兜底，任何一层失败都不会“点了没声音”）：
///   1. 本地缓存命中 → 原生播放器直接播，零延迟零流量
///   2. 未命中 → 从在线词典接口下载 mp3（单词语音约 5~10KB）→ 写缓存 → 播放
///   3. 下载失败 / 超时 / 非 Android → 回退系统 TTS（TtsService 逻辑完全不动）
///
/// 为什么一定要缓存：
///   · 同一个词反复听是常态，缓存后不必重复请求第三方；
///   · 第三方词典接口属于“能用但不确定”的资源，少请求就少被限流的概率；
///   · 断网时缓存过的词仍然能正常发音。
///
/// 竞态处理：连点不同单词时用 _seq 令牌，只有最后一次点击的结果会被播放，
/// 避免先发的慢请求回来把后发的音频盖掉。
///
/// 播放器：不引第三方音频插件，走 MainActivity.kt 里的 MediaPlayer 原生通道
/// （和之前拉起安装器的思路一致，少一个依赖少一份升级风险）。
/// ------------------------------------------------------------------
class AudioService {
  static const _channel = MethodChannel('wordmem/audio');

  /// 有道词典发音接口：type=1 英音、type=2 美音
  static String urlOf(String word, {int? accent}) {
    final a = accent ?? LocalStore.audioAccent;
    return 'https://dict.youdao.com/dictvoice?audio=${Uri.encodeComponent(word)}&type=$a';
  }

  static Dio? _dio;
  static int _seq = 0;

  /// 同一个词并发点击时复用同一次下载
  static final Map<String, Future<File?>> _inflight = {};

  /// 是否正在播放（UI 可以据此显示小喇叭动效，目前仅内部使用）
  static bool _playing = false;
  static bool get isPlaying => _playing;

  /// 测试钩子：非空时只回调、不触网也不调原生播放器
  /// （widget 测试里验证「切词自动朗读」用，生产代码不设置即保持原行为）
  static void Function(String word)? debugPlayHook;

  /// 朗读单词（对外统一入口，替代原来的 TtsService.speak）
  static Future<void> playWord(String raw) async {
    final word = raw.trim();
    if (word.isEmpty) return;

    final hook = debugPlayHook;
    if (hook != null) {
      hook(word);
      return;
    }

    final seq = ++_seq;
    // 先停掉可能正在朗读的 TTS，避免和音频叠在一起
    await TtsService.stop();

    // 用户在「我的 → 发音设置」里关掉在线发音，直接走系统 TTS
    if (!LocalStore.audioOnline) {
      await TtsService.speak(word);
      return;
    }

    File? file;
    try {
      file = await _ensureCached(word);
    } catch (_) {
      file = null;
    }

    // 期间又点了别的词，这次结果作废（不播、也不触发 TTS）
    if (seq != _seq) return;

    if (file == null) {
      // 下载失败 / 超时：退回系统 TTS
      await TtsService.speak(word);
      return;
    }

    try {
      _playing = true;
      await _channel.invokeMethod('play', {'path': file.path});
    } catch (_) {
      // 非 Android 平台或原生通道不可用 → 退回 TTS
      await TtsService.speak(word);
    } finally {
      _playing = false;
    }
  }

  static Future<void> stop() async {
    _seq++;
    await TtsService.stop();
    try {
      await _channel.invokeMethod('stop');
    } catch (_) {}
  }

  /* ==================== 缓存 ==================== */

  static Future<Directory> _dir() async {
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/audio_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// 文件名：词名归一化 + 口音 + FNV-1a 短哈希
  /// 用哈希而不是直接用词名，是为了避开 a/an、well-known 这类非法/易撞名的字符
  static String _cacheName(String word, int accent) {
    final lower = word.toLowerCase();
    final clean = lower.replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    final short = clean.length > 24 ? clean.substring(0, 24) : clean;
    return '${short}_${accent}_${_fnv1a('$lower#$accent')}.mp3';
  }

  static String _fnv1a(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  static Future<File?> _ensureCached(String word) async {
    final accent = LocalStore.audioAccent;
    final key = _cacheName(word, accent);
    final dir = await _dir();
    final file = File('${dir.path}/$key');

    // 大于 512 字节才认为是有效音频（防止把错误页缓存下来）
    if (await file.exists() && await file.length() > 512) return file;

    final existing = _inflight[key];
    if (existing != null) return existing;

    final task = _download(word, accent, file);
    _inflight[key] = task;
    try {
      return await task;
    } finally {
      _inflight.remove(key);
    }
  }

  static Future<File?> _download(String word, int accent, File target) async {
    _dio ??= Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 2),
      receiveTimeout: const Duration(seconds: 4),
      responseType: ResponseType.bytes,
      headers: {
        // 部分接口会拦空 UA
        'User-Agent': 'Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36',
      },
    ));

    try {
      // 再兜一层总超时：网络差的时候不让用户干等
      final res = await _dio!
          .get<List<int>>(urlOf(word, accent: accent))
          .timeout(const Duration(milliseconds: 2600));
      final bytes = res.data;
      if (bytes == null || bytes.length < 512) return null;
      await target.writeAsBytes(bytes, flush: true);
      return target;
    } catch (_) {
      return null;
    }
  }

  /// 缓存占用（设置页展示用）
  static Future<int> cacheSize() async {
    try {
      final dir = await _dir();
      var total = 0;
      await for (final e in dir.list()) {
        if (e is File) total += await e.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  /// 清空发音缓存
  static Future<void> clearCache() async {
    try {
      final dir = await _dir();
      await for (final e in dir.list()) {
        if (e is File) await e.delete();
      }
    } catch (_) {}
  }

  static String formatSize(int bytes) {
    if (bytes <= 0) return '0 KB';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
}
