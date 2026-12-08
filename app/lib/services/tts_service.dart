import 'package:flutter_tts/flutter_tts.dart';

/// 系统 TTS 发音：单词与例句朗读
class TtsService {
  static final FlutterTts _tts = FlutterTts();
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45); // 稍慢一点，便于跟读
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      _ready = true;
    } catch (_) {
      // 设备没有可用 TTS 引擎时静默降级
    }
  }

  /// 朗读（先停止上一条，避免叠音）
  static Future<void> speak(String text) async {
    final content = text.trim();
    if (content.isEmpty) return;
    await init();
    try {
      await _tts.stop();
      await _tts.speak(content);
    } catch (_) {
      // 忽略发音失败
    }
  }

  static Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
