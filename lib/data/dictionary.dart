import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/word_entry.dart';

/// 离线词库：加载 assets/dict.json，建前缀索引与词形还原反向索引。
class Dictionary {
  Dictionary._(this.entries, this._byWord, this._lemmaOf);

  /// 全部词条，按字母序。
  final List<WordEntry> entries;
  final Map<String, WordEntry> _byWord;

  /// 变形 -> 原形，如 gave -> give。
  final Map<String, String> _lemmaOf;

  static Future<Dictionary> load() async {
    final raw = await rootBundle.loadString('assets/dict.json');
    return Dictionary.fromJsonString(raw);
  }

  factory Dictionary.fromJsonString(String raw) {
    final list = (jsonDecode(raw) as List)
        .map((e) => WordEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    return Dictionary.fromEntries(list);
  }

  factory Dictionary.fromEntries(List<WordEntry> list) {
    final byWord = {for (final e in list) e.word: e};
    final lemmaOf = <String, String>{};
    for (final e in list) {
      final raw = e.exchange;
      if (raw == null) continue;
      for (final part in raw.split('/')) {
        final i = part.indexOf(':');
        if (i <= 0) continue;
        final form = part.substring(i + 1).toLowerCase();
        if (form.isNotEmpty && form != e.word && !byWord.containsKey(form)) {
          lemmaOf.putIfAbsent(form, () => e.word);
        }
      }
    }
    final sorted = [...list]..sort((a, b) => a.word.compareTo(b.word));
    return Dictionary._(sorted, byWord, lemmaOf);
  }

  /// 精确查找，支持词形还原。返回 (词条, 是否经还原命中)。
  (WordEntry?, bool) lookup(String query) {
    final q = query.trim().toLowerCase();
    final direct = _byWord[q];
    if (direct != null) return (direct, false);
    final lemma = _lemmaOf[q];
    if (lemma != null) return (_byWord[lemma], true);
    return (null, false);
  }

  /// 前缀联想，按词频排序（常用词在前）。
  List<WordEntry> suggest(String prefix, {int limit = 12}) {
    final q = prefix.trim().toLowerCase();
    if (q.isEmpty) return const [];
    // 二分找前缀区间起点
    var lo = 0, hi = entries.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (entries[mid].word.compareTo(q) < 0) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final hits = <WordEntry>[];
    for (var i = lo; i < entries.length && hits.length < 300; i++) {
      final e = entries[i];
      if (!e.word.startsWith(q)) break;
      hits.add(e);
    }
    // 词形还原命中也放进来（如输入 gave 联想 give）
    final (lemmaEntry, viaLemma) = lookup(q);
    if (viaLemma && lemmaEntry != null && !hits.contains(lemmaEntry)) {
      hits.add(lemmaEntry);
    }
    hits.sort((a, b) {
      if (a.word == q) return -1;
      if (b.word == q) return 1;
      return (a.frq ?? 1 << 30).compareTo(b.frq ?? 1 << 30);
    });
    return hits.take(limit).toList();
  }

  /// 拼写相近建议（编辑距离 <= 2），查不到词时用。
  List<WordEntry> similar(String query, {int limit = 6}) {
    final q = query.trim().toLowerCase();
    if (q.length < 3) return const [];
    final scored = <(int, WordEntry)>[];
    for (final e in entries) {
      if ((e.word.length - q.length).abs() > 2) continue;
      if (e.word[0] != q[0]) continue;
      final d = _editDistance(q, e.word, max: 2);
      if (d <= 2) scored.add((d, e));
    }
    scored.sort((a, b) {
      final byDist = a.$1.compareTo(b.$1);
      if (byDist != 0) return byDist;
      return (a.$2.frq ?? 1 << 30).compareTo(b.$2.frq ?? 1 << 30);
    });
    return scored.take(limit).map((s) => s.$2).toList();
  }

  static int _editDistance(String a, String b, {required int max}) {
    var prev = List.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = [i, ...List.filled(b.length, 0)];
      var rowMin = cur[0];
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        cur[j] = [
          prev[j] + 1,
          cur[j - 1] + 1,
          prev[j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
        if (cur[j] < rowMin) rowMin = cur[j];
      }
      if (rowMin > max) return max + 1;
      prev = cur;
    }
    return prev[b.length];
  }

  /// 汉英反向索引（懒构建）：中文义项 -> 英文词条。
  /// 数据来自 ECDICT 中文释义拆分，覆盖词库内全部中文义项；
  /// 它不是独立的汉英词典，长尾中文词可能查不到。
  Map<String, List<WordEntry>>? _zhIndex;

  Map<String, List<WordEntry>> get _chineseIndex {
    final cached = _zhIndex;
    if (cached != null) return cached;
    final index = <String, List<WordEntry>>{};
    final senseSplit = RegExp(r'[,，;；、/]');
    final strip = RegExp(r'^[\[\(<【][^\]\)>】]*[\]\)>】]\s*');
    for (final e in entries) {
      final seen = <String>{};
      for (final (_, senses) in e.senseGroups) {
        for (final rawSense in senses) {
          for (final part in rawSense.split(senseSplit)) {
            final sense = part.trim().replaceFirst(strip, '').trim();
            if (sense.isEmpty || sense.length > 12) continue;
            if (!RegExp(r'[一-鿿]').hasMatch(sense)) continue;
            if (!seen.add(sense)) continue;
            (index[sense] ??= []).add(e);
          }
        }
      }
    }
    for (final list in index.values) {
      list.sort((a, b) => (a.frq ?? 1 << 30).compareTo(b.frq ?? 1 << 30));
    }
    return _zhIndex = index;
  }

  /// 汉英查询：先精确义项命中，再义项包含匹配，按词频排序。
  List<WordEntry> searchChinese(String query, {int limit = 30}) {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final index = _chineseIndex;
    final exact = index[q] ?? const <WordEntry>[];
    final seen = <String>{for (final e in exact) e.word};
    final contains = <WordEntry>[];
    if (exact.length < limit) {
      for (final entry in index.entries) {
        if (entry.key == q || !entry.key.contains(q)) continue;
        for (final e in entry.value) {
          if (seen.add(e.word)) contains.add(e);
        }
      }
      contains.sort((a, b) => (a.frq ?? 1 << 30).compareTo(b.frq ?? 1 << 30));
    }
    return [...exact, ...contains].take(limit).toList();
  }

  /// 每日一词：从考试/常用词里按日期确定性选取，同一天不变。
  WordEntry dailyWord(DateTime date) {
    var pool = entries
        .where(
          (e) => e.tag != null && e.phonetic != null && (e.frq ?? 99999) > 800,
        )
        .toList();
    if (pool.isEmpty) pool = entries;
    final dayIndex =
        DateTime(date.year, date.month, date.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    // 简单哈希打散，避免相邻日期选到字母相邻的词
    final idx = (dayIndex * 2654435761) % pool.length;
    return pool[idx.abs()];
  }
}
