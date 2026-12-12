import 'dart:convert';

import '../models/word_entry.dart';

/// 生词本导入/导出与通用数据备份。
///
/// 只支持通用 CSV / TXT / JSON 格式；有道生词本的具体导出格式
/// 未经验证，不宣称兼容——从有道导出的文件若为 CSV/TXT 可尝试
/// 按通用规则解析，解析不到的列会被跳过并在报告中计数。

/// 导出 CSV：word,phonetic,translation 三列，标准引号转义。
String exportFavoritesCsv(List<WordEntry> entries) {
  String cell(String value) =>
      '"${value.replaceAll('"', '""').replaceAll('\n', ' ')}"';
  final buffer = StringBuffer('word,phonetic,translation\n');
  for (final e in entries) {
    buffer.writeln(
      '${cell(e.word)},${cell(e.phonetic ?? '')},${cell(e.translation)}',
    );
  }
  return buffer.toString();
}

/// 导出 TXT：每行「单词 /音标/ 释义」。
String exportFavoritesTxt(List<WordEntry> entries) {
  final buffer = StringBuffer();
  for (final e in entries) {
    final phonetic = e.phonetic == null ? '' : ' /${e.phonetic}/';
    buffer.writeln('${e.word}$phonetic ${e.briefSense}');
  }
  return buffer.toString();
}

/// 导入解析结果。
class ImportParseResult {
  const ImportParseResult({
    required this.words,
    required this.totalRows,
    required this.skippedRows,
  });

  /// 解析出的英文单词（已小写、去重、保持首次出现顺序）。
  final List<String> words;
  final int totalRows;
  final int skippedRows;
}

final _wordPattern = RegExp(r"^[A-Za-z][A-Za-z' -]*$");

String? _cleanWord(String raw) {
  var w = raw.trim().replaceAll('"', '').trim().toLowerCase();
  // 去掉行首序号，如 "1. abandon" / "1、abandon"
  w = w.replaceFirst(RegExp(r'^\d+\s*[.、)]\s*'), '');
  if (w.isEmpty || w.length > 40) return null;
  if (!_wordPattern.hasMatch(w)) return null;
  return w;
}

/// 解析 CSV 文本：取每行第一列为单词，自动跳过表头。
/// 支持带引号的单元格与逗号/分号/制表符分隔。
ImportParseResult parseImportCsv(String content) {
  final lines = const LineSplitter().convert(content);
  final words = <String>[];
  final seen = <String>{};
  var total = 0;
  var skipped = 0;
  for (final line in lines) {
    if (line.trim().isEmpty) continue;
    total++;
    final firstCell = _firstCsvCell(line);
    final word = _cleanWord(firstCell);
    if (word == null || word == 'word' || word == '单词') {
      skipped++;
      continue;
    }
    if (seen.add(word)) words.add(word);
  }
  return ImportParseResult(
    words: words,
    totalRows: total,
    skippedRows: skipped,
  );
}

String _firstCsvCell(String line) {
  final trimmed = line.trimLeft();
  if (trimmed.startsWith('"')) {
    final buffer = StringBuffer();
    for (var i = 1; i < trimmed.length; i++) {
      final ch = trimmed[i];
      if (ch == '"') {
        if (i + 1 < trimmed.length && trimmed[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          break;
        }
      } else {
        buffer.write(ch);
      }
    }
    return buffer.toString();
  }
  final sep = RegExp(r'[,;\t]').firstMatch(trimmed);
  return sep == null ? trimmed : trimmed.substring(0, sep.start);
}

/// 解析 TXT 文本：每行取第一个英文词（或词组）为单词。
/// 兼容「abandon vt. 放弃」「abandon /əˈbændən/ …」等常见行格式。
ImportParseResult parseImportTxt(String content) {
  final lines = const LineSplitter().convert(content);
  final words = <String>[];
  final seen = <String>{};
  var total = 0;
  var skipped = 0;
  final leadingWord = RegExp(r"^\s*(?:\d+\s*[.、)]\s*)?([A-Za-z][A-Za-z'-]*)");
  for (final line in lines) {
    if (line.trim().isEmpty) continue;
    total++;
    final match = leadingWord.firstMatch(line);
    final word = match == null ? null : _cleanWord(match.group(1)!);
    if (word == null) {
      skipped++;
      continue;
    }
    if (seen.add(word)) words.add(word);
  }
  return ImportParseResult(
    words: words,
    totalRows: total,
    skippedRows: skipped,
  );
}

/// 按扩展名/内容自动选择 CSV 或 TXT 解析。
ImportParseResult parseImport(String content, {String? fileName}) {
  final name = (fileName ?? '').toLowerCase();
  if (name.endsWith('.csv')) return parseImportCsv(content);
  if (name.endsWith('.txt')) return parseImportTxt(content);
  // 无扩展名时看首行是否像 CSV（带逗号且首列为英文词）
  final firstLine = content
      .split('\n')
      .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
  return firstLine.contains(',')
      ? parseImportCsv(content)
      : parseImportTxt(content);
}

/// 通用数据备份（JSON）：生词本 + 历史 + 设置，绝不含 API Key。
class BackupData {
  const BackupData({
    required this.favorites,
    required this.history,
    required this.preferUk,
    required this.glassQuality,
  });

  final List<String> favorites;
  final List<String> history;
  final bool preferUk;
  final int glassQuality;

  String encode() => const JsonEncoder.withIndent('  ').convert({
    'app': 'Lexisle',
    'backupVersion': 1,
    'exportedAt': DateTime.now().toIso8601String(),
    'favorites': favorites,
    'history': history,
    'settings': {'preferUk': preferUk, 'glassQuality': glassQuality},
  });

  static BackupData? tryDecode(String content) {
    try {
      final json = jsonDecode(content);
      if (json is! Map<String, dynamic>) return null;
      List<String> readList(String key) =>
          ((json[key] as List?) ?? const []).whereType<String>().toList();
      final settings = json['settings'] as Map<String, dynamic>? ?? const {};
      return BackupData(
        favorites: readList('favorites'),
        history: readList('history'),
        preferUk: settings['preferUk'] as bool? ?? false,
        glassQuality: (settings['glassQuality'] as int? ?? 1).clamp(0, 2),
      );
    } catch (_) {
      return null;
    }
  }
}
