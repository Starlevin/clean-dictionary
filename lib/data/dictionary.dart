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
        // 代码 1 的值是形态代码串（pd/dp/s3…），不是词形，
        // 不建回查索引（否则查 pd 会误命中 wanted）。
        if (part.substring(0, i) == '1') continue;
        final form = part.substring(i + 1).toLowerCase();
        // 已知错误词形不建回查索引（管线已排除，这里兜底）。
        const badForms = {'feets', 'mader', 'gones', 'bthe', 'childrens'};
        if (form.isNotEmpty &&
            form != e.word &&
            !badForms.contains(form) &&
            !byWord.containsKey(form)) {
          lemmaOf.putIfAbsent(form, () => e.word);
        }
      }
    }
    final sorted = [...list]..sort((a, b) => a.word.compareTo(b.word));
    return Dictionary._(sorted, byWord, lemmaOf);
  }

  /// 精确查找，支持词形还原。返回 (词条, 是否经还原命中)。
  /// 大小写缩写分条：全大写 WHO/US/IT 命中文缩写条（世界卫生组织/
  /// 美国/信息技术）；who/Who/us/It 等普通词与句首大写命中小写条
  /// （谁/我们/它），专有义不混排第一。
  /// 直/弯撇号统一：hasn't 与 hasn’t 同一命中。
  static String normalizeApostrophes(String s) =>
      s.replaceAll(RegExp(r'[’‘`´]'), "'");

  /// 别名 -> 词条词（0.11.4 日常直查）：连字符/英式拼写变体
  /// 落到同一精校条目，不另建重复条目。e-mail 与 email 同条，
  /// globalisation（英式）与 globalization 同条。
  static const Map<String, String> kAliases = {
    'e-mail': 'email',
    'globalisation': 'globalization',
    'qr-code': 'QR code',
    'log-in': 'log in',
    'sign-in': 'sign in',
    'sign-up': 'sign up',
    'log-out': 'log out',
  };

  /// 大小写不敏感的缩写词头：url/vpn/ai 与 URL/VPN/AI 同一概念，
  /// 小写输入也直达缩写条（与 WHO/US/IT 不同，后者小写是普通词）。
  static const Set<String> kCaseInsensitiveAbbr = {'URL', 'VPN', 'AI'};

  (WordEntry?, bool) lookup(String query) {
    final raw = normalizeApostrophes(
      query.trim().replaceAll(RegExp(r'\s+'), ' '),
    );
    if (raw.length >= 2 && raw == raw.toUpperCase()) {
      final abbr = _byWord[raw];
      if (abbr != null && abbr.word == raw) return (abbr, false);
    }
    // 词条词原样命中（含大写短语 QR code）。
    final exact = _byWord[raw];
    if (exact != null) return (exact, false);
    final q = raw.toLowerCase();
    final direct = _byWord[q];
    if (direct != null) return (direct, false);
    // 别名与大小写不敏感缩写：有定义先给准确义，不落近拼建议
    // （online 不推 outline、app 不跳 apt、VPN 不跳 van）。
    final alias = kAliases[q];
    if (alias != null && _byWord[alias] != null) {
      return (_byWord[alias], false);
    }
    final upper = q.toUpperCase();
    if (kCaseInsensitiveAbbr.contains(upper) && _byWord[upper] != null) {
      return (_byWord[upper], false);
    }
    final lemma = _lemmaOf[q];
    if (lemma != null) return (_byWord[lemma], true);
    return (null, false);
  }

  /// 短语条目精确查找（如 "according to"）；无条目返回 null，
  /// 调用方须明确提示并回退逐词对照，不得把逐词结果冒充短语释义。
  /// 大小写/连字符变体归一（QR code / qr code / qr-code 同条）。
  WordEntry? lookupPhrase(String query) {
    final q = normalizeApostrophes(
      query.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' '),
    );
    final alias = kAliases[q];
    if (alias != null && _byWord[alias] != null) return _byWord[alias];
    if (!q.contains(' ')) return null;
    final direct = _byWord[q];
    if (direct != null) return direct;
    // 词条词含大写字母的短语（QR code）按小写形匹配。
    for (final e in entries) {
      if (e.word.contains(' ') && e.word.toLowerCase() == q) return e;
    }
    return null;
  }

  /// 前缀联想，按词频排序（常用词在前）。
  List<WordEntry> suggest(String prefix, {int limit = 12}) {
    final raw = normalizeApostrophes(prefix.trim());
    final q = raw.toLowerCase();
    if (q.isEmpty) return const [];
    // 全大写缩写（WHO/US/IT）联想置顶，普通词仍按小写联想。
    final abbr =
        (raw.length >= 2 && raw == raw.toUpperCase()) ? _byWord[raw] : null;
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
    // 别名/大小写不敏感缩写/含大写短语也进联想：输入 e-ma、
    // globalis、vp、qr 都能看到目标条目，不只剩近拼词。
    for (final alias in kAliases.entries) {
      if (alias.key.startsWith(q) || q.startsWith(alias.key)) {
        final target = _byWord[alias.value];
        if (target != null && !hits.contains(target)) hits.add(target);
      }
    }
    for (final abbrWord in [...kCaseInsensitiveAbbr, 'QR code']) {
      if (abbrWord.toLowerCase().startsWith(q)) {
        final target = _byWord[abbrWord];
        if (target != null && !hits.contains(target)) hits.add(target);
      }
    }
    hits.sort((a, b) {
      if (a.word == q) return -1;
      if (b.word == q) return 1;
      return (a.frq ?? 1 << 30).compareTo(b.frq ?? 1 << 30);
    });
    final result = hits.take(limit).toList();
    if (abbr != null && abbr.word == raw && !result.contains(abbr)) {
      result.insert(0, abbr);
    }
    return result;
  }

  /// 首字母分桶（懒构建）：拼写建议只扫同首字母桶，
  /// 避免每次按键全表扫描 26k 词条。
  Map<String, List<WordEntry>>? _byFirstLetter;

  Map<String, List<WordEntry>> get _firstLetterIndex {
    final cached = _byFirstLetter;
    if (cached != null) return cached;
    final index = <String, List<WordEntry>>{};
    for (final e in entries) {
      if (e.word.isEmpty) continue;
      (index[e.word[0]] ??= []).add(e);
    }
    return _byFirstLetter = index;
  }

  /// 拼写相近建议（编辑距离 <= 2），查不到词时用。
  List<WordEntry> similar(String query, {int limit = 6}) {
    final q = normalizeApostrophes(query.trim().toLowerCase());
    if (q.length < 3) return const [];
    final scored = <(int, WordEntry)>[];
    for (final e in _firstLetterIndex[q[0]] ?? const <WordEntry>[]) {
      if ((e.word.length - q.length).abs() > 2) continue;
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

}
