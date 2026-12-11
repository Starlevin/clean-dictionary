import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/models/word_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final dict = Dictionary.fromEntries(const [
    WordEntry(
      word: 'give',
      translation: 'vt. 给, 授予',
      phonetic: 'giv',
      exchange: 'd:given/p:gave/i:giving/3:gives',
      tag: 'cet4',
      frq: 98,
    ),
    WordEntry(
      word: 'child',
      translation: 'n. 孩子',
      exchange: 's:children',
      tag: 'cet4',
      frq: 115,
    ),
    WordEntry(
      word: 'abandon',
      translation: 'vt. 放弃, 抛弃\nn. 放任',
      exchange: 'd:abandoned/p:abandoned/i:abandoning/3:abandons',
      tag: 'cet4 cet6 ky',
      frq: 2182,
    ),
    WordEntry(word: 'ability', translation: 'n. 能力', frq: 500),
    WordEntry(word: 'able', translation: 'adj. 能够的', frq: 300),
  ]);

  test('精确查找', () {
    final (entry, viaLemma) = dict.lookup('Abandon');
    expect(entry?.word, 'abandon');
    expect(viaLemma, isFalse);
  });

  test('词形还原 gave -> give, children -> child', () {
    expect(dict.lookup('gave').$1?.word, 'give');
    expect(dict.lookup('gave').$2, isTrue);
    expect(dict.lookup('children').$1?.word, 'child');
    expect(dict.lookup('giving').$1?.word, 'give');
  });

  test('前缀联想按词频排序', () {
    final hits = dict.suggest('ab');
    expect(
      hits.map((e) => e.word),
      containsAll(['able', 'ability', 'abandon']),
    );
    expect(hits.first.word, 'able'); // frq 最小
  });

  test('拼写相近建议', () {
    final hits = dict.similar('abandn');
    expect(hits.map((e) => e.word), contains('abandon'));
  });

  test('释义分组与标签中文名', () {
    final (entry, _) = dict.lookup('abandon');
    expect(entry!.senseGroups.length, 2);
    expect(entry.senseGroups.first.$1, 'vt');
    expect(entry.tagLabels, ['四级', '六级', '考研']);
    expect(entry.exchangeForms.map((f) => f.$2), contains('abandoning'));
  });

  test('每日一词同一天稳定', () {
    final a = dict.dailyWord(DateTime(2026, 12, 11));
    final b = dict.dailyWord(DateTime(2026, 12, 11, 23, 59));
    expect(a.word, b.word);
  });
}
