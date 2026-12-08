import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/services/audio_service.dart';

/// 【在线发音】纯逻辑测试
/// 不触碰原生通道与本地缓存，只验证 URL 拼装（口音参数、特殊字符转义）与体积格式化。
void main() {
  group('在线词典 URL', () {
    test('默认美音是 type=2', () {
      expect(AudioService.urlOf('hello', accent: 2),
          'https://dict.youdao.com/dictvoice?audio=hello&type=2');
    });

    test('英音是 type=1', () {
      expect(AudioService.urlOf('hello', accent: 1),
          'https://dict.youdao.com/dictvoice?audio=hello&type=1');
    });

    test('带斜杠/空格的词条会被正确转义（避免请求到错误路径）', () {
      final url = AudioService.urlOf('a/an', accent: 2);
      expect(url.contains('audio=a%2Fan'), isTrue);
      expect(url.contains(' '), isFalse);

      final phrase = AudioService.urlOf('give up', accent: 2);
      expect(phrase.contains('audio=give%20up'), isTrue);
    });

    test('中文与特殊符号也不会破坏 URL', () {
      final url = AudioService.urlOf("don't", accent: 2);
      expect(url.contains("audio=don't") || url.contains('audio=don%27t'), isTrue);
    });
  });

  group('缓存体积格式化', () {
    test('0 与负数显示 0 KB', () {
      expect(AudioService.formatSize(0), '0 KB');
      expect(AudioService.formatSize(-1), '0 KB');
    });

    test('KB 级别取整', () {
      expect(AudioService.formatSize(2048), '2 KB');
    });

    test('MB 级别保留一位小数', () {
      expect(AudioService.formatSize(3 * 1024 * 1024), '3.0 MB');
    });
  });
}
