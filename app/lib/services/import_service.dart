import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';

import '../core/api_client.dart';

/// 一行解析结果：word 为空说明这一行有错误
class ImportRow {
  final int line;
  final String word;
  final String phonetic;
  final String meaning;
  final String sentence;
  final String sentenceCn;
  final String imageUrl;
  final String? error;

  const ImportRow({
    required this.line,
    required this.word,
    required this.phonetic,
    required this.meaning,
    required this.sentence,
    required this.sentenceCn,
    required this.imageUrl,
    this.error,
  });

  bool get isOk => error == null;
}

class PickedFile {
  final String name;
  final List<int> bytes;

  PickedFile(this.name, this.bytes);
}

/// 导入服务：选择本地 txt/csv → 解析预览 → 上传生成自定义词本
class ImportService {
  /// 选择文件（限制 csv / txt）
  static Future<PickedFile?> pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'txt'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null) return null;
    return PickedFile(file.name, bytes);
  }

  /// 解析文件内容，返回预览行（异常行带 error 文案，导入时自动跳过）
  static List<ImportRow> parse(List<int> bytes) {
    var content = utf8.decode(bytes, allowMalformed: true);
    if (content.startsWith('\uFEFF')) {
      content = content.substring(1);
    }
    // 先按分隔符粗判，再交给 csv 解析，支持引号内逗号
    final delimiter = content.contains('\t')
        ? '\t'
        : (content.contains(',') ? ',' : (content.contains('，') ? '，' : ','));

    List<List<dynamic>> rows;
    try {
      rows = const CsvToListConverter(shouldParseNumbers: false)
          .convert(content, fieldDelimiter: delimiter, eol: '\n');
    } catch (_) {
      rows = content
          .split(RegExp(r'\r?\n'))
          .where((e) => e.trim().isNotEmpty)
          .map((e) => e.split(delimiter))
          .toList();
    }

    final result = <ImportRow>[];
    var line = 0;
    for (final row in rows) {
      line++;
      if (row.isEmpty) continue;
      final cols = row.map((e) => e.toString().trim()).toList();
      final first = cols.isNotEmpty ? cols[0] : '';
      if (first.isEmpty) continue;
      // 跳过表头
      final lower = first.toLowerCase();
      if (line == 1 &&
          (lower.contains('单词') || lower == 'word' || lower.contains('phonetic'))) {
        continue;
      }
      final word = first;
      String? error;
      if (word.length > 60) {
        error = '单词过长，已跳过';
      }
      result.add(ImportRow(
        line: line,
        word: word,
        phonetic: _at(cols, 1),
        meaning: _at(cols, 2),
        sentence: _at(cols, 3),
        sentenceCn: _at(cols, 4),
        imageUrl: _at(cols, 5),
        error: error,
      ));
    }
    return result;
  }

  /// 上传文件生成词本；bookId 为空表示新建词本
  static Future<Map<String, dynamic>> upload(PickedFile file, {String? name, int? bookId}) async {
    final data = await Api.uploadBytes(
      '/word-books/import',
      file.name,
      file.bytes,
      extra: {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (bookId != null) 'bookId': bookId.toString(),
      },
    );
    return Map<String, dynamic>.from(data as Map);
  }

  static String _at(List<String> cols, int i) => i < cols.length ? cols[i] : '';
}
