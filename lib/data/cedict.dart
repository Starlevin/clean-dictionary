import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;

/// CC-CEDICT 汉英完整索引（assets/cedict.tsv.gz，125,571 条全量，
/// 不是高频子集）。
///
/// 来源与许可：CC-CEDICT, maintained by the CC-CEDICT community,
/// published by MDBG. Referenced work: CEDICT © 1997, 1998
/// Paul Andrew Denisowski. 许可 CC BY-SA 4.0
/// (https://creativecommons.org/licenses/by-sa/4.0/)，
/// 出处 https://www.mdbg.net/chinese/dictionary?page=cc-cedict 。
/// 本索引为改编数据（去量词段、义项分号合并、gzip TSV 存储，
/// 繁体与简体相同时繁体列留空），沿用 CC BY-SA 4.0，
/// 与应用代码/音标/例句/录音分开记录。
/// 完整署名见 docs/CC-CEDICT-ATTRIBUTION.txt 与设置「关于」。
class CedictEntry {
  const CedictEntry({
    required this.traditional,
    required this.simplified,
    required this.pinyin,
    required this.senses,
  });

  final String traditional;
  final String simplified;

  /// 数字声调拼音，如 "yin2 hang2"。
  final String pinyin;

  /// 英文义项（分号分隔）。
  final String senses;

  /// 声调符号拼音，如 "yínháng"。
  String get pinyinMarks => pinyinToMarks(pinyin);
}

class Cedict {
  Cedict._(this.entries, this._bySimplified, this._byTraditional, this._byChar);

  final List<CedictEntry> entries;

  /// 简体键 -> 全部同形条目（不同读音/义项不覆写）。
  final Map<String, List<CedictEntry>> _bySimplified;

  /// 繁体键 -> 全部同形条目。
  final Map<String, List<CedictEntry>> _byTraditional;

  /// 单字 -> 词头含该字的条目（包含匹配只扫候选集，
  /// 避免 125,571 条全表扫描拖慢逐字输入联想）。
  final Map<String, List<CedictEntry>> _byChar;

  /// 加载随包完整索引：gzip 解压 + TSV 解析 + 简繁双索引构建
  /// 全部在后台 isolate 完成，不阻塞首帧；冷启首次汉英查询
  /// 等待的就是这一次加载（耗时见验收报告）。
  static Future<Cedict> load() async {
    final data = await rootBundle.load('assets/cedict.tsv.gz');
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final list = await compute(_parseCedictGzip, bytes);
    return Cedict.fromEntries(list);
  }

  /// 从解压后的 TSV 文本解析（测试与耗时测量用）。
  factory Cedict.fromTsvString(String raw) =>
      Cedict.fromEntries(_parseCedictTsv(raw));

  factory Cedict.fromEntries(List<CedictEntry> list) {
    final bySimp = <String, List<CedictEntry>>{};
    final byTrad = <String, List<CedictEntry>>{};
    final byChar = <String, List<CedictEntry>>{};
    for (final e in list) {
      (bySimp[e.simplified] ??= []).add(e);
      (byTrad[e.traditional] ??= []).add(e);
      for (final ch in {...e.simplified.split(''), ...e.traditional.split('')}) {
        (byChar[ch] ??= []).add(e);
      }
    }
    return Cedict._(list, bySimp, byTrad, byChar);
  }

  /// 汉英查询：简/繁精确命中优先（同形多义全列），
  /// 其次词头包含匹配。结果按词头长度、拼音排序。
  List<CedictEntry> search(String query, {int limit = 30}) {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final exact = <CedictEntry>[
      ...?_bySimplified[q],
      if (_byTraditional[q] case final trad?)
        for (final e in trad)
          if (e.simplified != q) e,
    ];
    if (exact.length >= limit) return exact.take(limit).toList();
    final seen = exact.toSet();
    final contains = <CedictEntry>[];
    // 候选集：含查询首字的条目（完整词包含匹配必然含首字）。
    for (final e in _byChar[q[0]] ?? const <CedictEntry>[]) {
      if (seen.contains(e)) continue;
      if (e.simplified.contains(q) || e.traditional.contains(q)) {
        contains.add(e);
      }
    }
    contains.sort((a, b) {
      final byLen = a.simplified.length.compareTo(b.simplified.length);
      if (byLen != 0) return byLen;
      return a.pinyin.compareTo(b.pinyin);
    });
    return [...exact, ...contains].take(limit).toList();
  }
}

/// 后台 isolate 入口：gzip 解压后按 TSV 解析全部条目。
List<CedictEntry> _parseCedictGzip(List<int> bytes) =>
    _parseCedictTsv(utf8.decode(gzip.decode(bytes)));

List<CedictEntry> _parseCedictTsv(String raw) {
  final list = <CedictEntry>[];
  for (final line in raw.split('\n')) {
    if (line.isEmpty) continue;
    final parts = line.split('\t');
    if (parts.length != 4) continue;
    list.add(
      CedictEntry(
        traditional: parts[0].isEmpty ? parts[1] : parts[0],
        simplified: parts[1],
        pinyin: parts[2],
        senses: parts[3],
      ),
    );
  }
  return list;
}

/// 数字声调拼音转声调符号：yin2 hang2 -> yínháng，lu:4 -> lǜ。
String pinyinToMarks(String numeric) {
  const marks = {
    'a': 'āáǎà',
    'e': 'ēéěè',
    'i': 'īíǐì',
    'o': 'ōóǒò',
    'u': 'ūúǔù',
    'ü': 'ǖǘǚǜ',
  };
  return numeric
      .split(' ')
      .map((syllable) {
        final m = RegExp(r'^([A-Za-z:]+)([1-5])$').firstMatch(syllable);
        if (m == null) return syllable;
        var body = m.group(1)!.replaceAll('u:', 'ü').replaceAll('U:', 'Ü');
        final tone = int.parse(m.group(2)!);
        if (tone == 5) return body;
        // 标调位置：a/e 优先，其次 ou 的 o，否则最后一个元音。
        final lower = body.toLowerCase();
        int idx;
        if (lower.contains('a')) {
          idx = lower.indexOf('a');
        } else if (lower.contains('e')) {
          idx = lower.indexOf('e');
        } else if (lower.contains('ou')) {
          idx = lower.indexOf('o');
        } else {
          idx = lower.lastIndexWhere((c) => 'aeiouü'.contains(c));
        }
        if (idx < 0) return body;
        final vowel = lower[idx];
        final marked = marks[vowel]![tone - 1];
        final replacement = body[idx] == vowel ? marked : marked.toUpperCase();
        body = body.replaceRange(idx, idx + 1, replacement);
        return body;
      })
      .join(' ');
}

extension on String {
  int lastIndexWhere(bool Function(String) test) {
    for (var i = length - 1; i >= 0; i--) {
      if (test(this[i])) return i;
    }
    return -1;
  }
}
