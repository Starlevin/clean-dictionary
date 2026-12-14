import 'dart:io';

import 'package:clean_dictionary/data/dictionary.dart';
import 'package:flutter_test/flutter_test.dart';

/// WN30 英英释义截断修复回归（tools/apply_wn30_gloss.py）。
/// 数据层读真实 assets/dict.json：2693 条截断行已用 Princeton WordNet 3.0
/// 完整 gloss 修复，剩余 142 条为无精确匹配的 excluded 行（保留省略号）。
void main() {
  late Dictionary dict;

  setUpAll(() {
    dict = Dictionary.fromJsonString(
      File('assets/dict.json').readAsStringSync(),
    );
  });

  List<String> defLines(String word) {
    final (entry, _) = dict.lookup(word);
    expect(entry, isNotNull, reason: '$word 应在词库中');
    return (entry!.definition ?? '').split('\n');
  }

  test('bank 英英首行是金融义（自编补义），原河岸/堆/排义保留', () {
    final lines = defLines('bank');
    expect(lines.first, startsWith('n. a financial institution'));
    expect(lines.first, contains('keep money'));
    expect(lines.join('\n'), contains('sloping land'));
    expect(lines.join('\n'), contains('long ridge or pile'));
  });

  test('record 名词义已修复无截断，动词义存在', () {
    final lines = defLines('record');
    expect(lines.first, startsWith('n. anything'));
    expect(lines.first, contains('information about past events'));
    expect(lines.any((l) => l.startsWith('v. to write down')), isTrue);
    expect(lines.any((l) => l.endsWith('…')), isFalse);
  });

  test('抽查已修复词：完整 gloss 且无截断省略号', () {
    // abandonment 第 2 行、absolute 第 1 行、actuary（无句点词性标记 n ）
    expect(
      defLines('abandonment')[1],
      'n. the voluntary surrender of property (or a right to property) '
      'without attempting to reclaim it or give it away',
    );
    expect(defLines('absolute').first, contains('beyond human control'));
    expect(
      defLines('actuary').first,
      endsWith('calculate insurance premiums)'),
    );
    for (final w in ['abandonment', 'absolute', 'actuary', 'abduction']) {
      expect(
        defLines(w).any((l) => l.endsWith('…')),
        isFalse,
        reason: '$w 不应再有截断行',
      );
    }
  });

  test('全库剩余截断行 137 条（142 excluded 减 0.10.0 核心义覆盖的 5 条）', () {
    var truncated = 0;
    for (final entry in dict.entries) {
      for (final line in (entry.definition ?? '').split('\n')) {
        if (line.endsWith('…')) truncated++;
      }
    }
    expect(truncated, 137);
  });
}
