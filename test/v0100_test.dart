import 'dart:io';

import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/examples.dart';
import 'package:flutter_test/flutter_test.dart';

/// 0.10.0 高频词义与发音分组回归（tools/core_overrides.py 自编核心义）。
/// 数据层读真实 assets/dict.json，验证真实搜索路径。
void main() {
  late Dictionary dict;

  setUpAll(() {
    dict = Dictionary.fromJsonString(
      File('assets/dict.json').readAsStringSync(),
    );
  });

  String firstSense(String q) => dict.lookup(q).$1!.translation.split('\n').first;
  String firstDef(String q) =>
      (dict.lookup(q).$1!.definition ?? '').split('\n').first;

  test('功能词首义是常用义，不是专名/缩写义', () {
    expect(firstSense('who'), contains('谁'));
    expect(firstDef('who'), contains('which person'));
    expect(firstSense('us'), contains('我们'));
    expect(firstDef('us'), contains('object form of we'));
    expect(firstSense('it'), contains('它'));
    expect(firstDef('it'), isNot(contains('computers')));
    expect(firstSense('its'), contains('它的'));
    expect(firstSense('as'), contains('作为'));
    expect(firstDef('as'), isNot(contains('arsenic')));
    expect(firstSense('an'), contains('一个'));
    expect(firstDef('an'), isNot(contains('nursing')));
    expect(firstSense('me'), contains('我'));
    expect(firstDef('me'), isNot(contains('New England')));
    expect(firstSense('he'), contains('他'));
    expect(firstDef('he'), isNot(contains('Hebrew')));
    expect(firstSense('am'), contains('be'));
    expect(firstDef('am'), isNot(contains('radioactive')));
    expect(firstSense('are'), contains('be'));
    expect(firstDef('are'), isNot(contains('square meters')));
    expect(firstSense('can'), contains('能'));
    expect(firstDef('can'), contains('able to'));
    expect(firstSense('a'), contains('一个'));
    expect(firstSense('the'), contains('特指'));
    expect(firstSense('or'), contains('或'));
    expect(firstSense('at'), contains('在'));
    expect(firstSense('more'), contains('更多'));
    expect(firstDef('more'), isNot(contains('statesman')));
  });

  test('大小写缩写分条：WHO/US/IT 全大写命中，句首大写走普通词', () {
    expect(dict.lookup('WHO').$1!.word, 'WHO');
    expect(firstSense('WHO'), contains('世界卫生组织'));
    expect(dict.lookup('Who').$1!.word, 'who');
    expect(dict.lookup('who').$1!.word, 'who');
    expect(dict.lookup('US').$1!.word, 'US');
    expect(firstSense('US'), contains('美国'));
    expect(dict.lookup('Us').$1!.word, 'us');
    expect(dict.lookup('IT').$1!.word, 'IT');
    expect(firstSense('IT'), contains('信息技术'));
    expect(dict.lookup('It').$1!.word, 'it');
    // 全大写普通词仍回小写条，不误命中。
    expect(dict.lookup('GO').$1!.word, 'go');
    expect(dict.lookup('I').$1!.word, 'i');
    // 联想：全大写 WHO 置顶缩写条。
    expect(dict.suggest('WHO').first.word, 'WHO');
    expect(dict.suggest('who').first.word, 'who');
  });

  test('be/do/have 各形式直查且原形正确', () {
    for (final (form, lemma) in [
      ('am', 'be'), ('is', 'be'), ('are', 'be'),
      ('was', 'be'), ('were', 'be'), ('been', 'be'),
      ('does', 'do'), ('did', 'do'),
      ('has', 'have'), ('had', 'have'),
    ]) {
      final e = dict.lookup(form).$1;
      expect(e, isNotNull, reason: form);
      expect(e!.exchange, contains('0:$lemma'), reason: '$form 原形应为 $lemma');
    }
    // does 首义 do 三单，doe 复数列后不抢首。
    expect(firstSense('does'), contains('第三人称单数'));
    expect(dict.lookup('does').$1!.translation, contains('母鹿'));
    expect(dict.lookup('does').$1!.exchange, isNot(contains('doe')));
  });

  test('词形补条双向：were/gotten/hanged/learnt/lied/shined/bases/farthest', () {
    for (final (form, lemma) in [
      ('were', 'be'), ('gotten', 'get'), ('hanged', 'hang'),
      ('learnt', 'learn'), ('lied', 'lie'), ('shined', 'shine'),
      ('bases', 'base'), ('farthest', 'far'),
    ]) {
      final e = dict.lookup(form).$1;
      expect(e, isNotNull, reason: form);
      expect(e!.word, form, reason: '$form 应有原始词条');
      expect(e.exchange, contains('0:$lemma'), reason: form);
      // 原形条词形表含该形式（双向）。
      final lemmaEntry = dict.lookup(lemma).$1!;
      expect(
        lemmaEntry.exchangeForms.map((f) => f.$2),
        contains(form),
        reason: '$lemma 词形表应含 $form',
      );
    }
    // bases 区分 base/basis 两义。
    final bases = dict.lookup('bases').$1!;
    expect(bases.translation, contains('base 的复数'));
    expect(bases.translation, contains('basis 的复数'));
    expect(dict.lookup('basis').$1!.exchange, contains('s:bases'));
    // hanged 只用于绞刑，hung 保留。
    expect(firstSense('hanged'), contains('绞'));
    expect(dict.lookup('hang').$1!.exchange, contains('p:hung'));
  });

  test('基础短语直查整体命中，不拆词', () {
    for (final phrase in [
      'boarding pass', 'air conditioner', 'credit card', 'good night',
      'look after', 'pick up', 'check in', 'check out', 'as soon as',
      'by the way', 'how much', 'take care', 'take place',
      'look forward to', 'take part in',
    ]) {
      final e = dict.lookupPhrase(phrase);
      expect(e, isNotNull, reason: phrase);
      expect(e!.word, phrase);
      expect(examplesFor(phrase), isNotEmpty, reason: '$phrase 应有例句');
    }
    expect(dict.lookup('wi-fi').$1!.translation, contains('无线'));
    expect(dict.lookup('Wi-Fi').$1!.word, 'wi-fi');
    expect(dict.lookup('wifi').$1!.translation, contains('无线'));
    expect(dict.lookup('booking').$1!.translation, contains('预订'));
    expect(firstSense('booking'), contains('预订'));
  });

  test('高频词与短语均有自编双语例句，缩写例句不串词', () {
    for (final w in [
      'a', 'an', 'the', 'i', 'me', 'he', 'us', 'it', 'its', 'who',
      'or', 'as', 'at', 'am', 'is', 'are', 'was', 'were', 'been',
      'do', 'does', 'did', 'have', 'has', 'had', 'can', 'may', 'will',
      'more', 'go', 'run', 'take', 'get', 'book', 'booking',
    ]) {
      expect(examplesFor(w), isNotEmpty, reason: w);
    }
    expect(examplesFor('WHO').first.en, contains('WHO'));
    expect(examplesFor('who').first.en, contains('Who is'));
    expect(examplesFor('US').first.zh, contains('美国'));
    expect(examplesFor('us').first.zh, contains('我们'));
  });

  test('go/run/take/get/book 常用义优先', () {
    expect(firstSense('go'), contains('去'));
    expect(firstSense('run'), contains('跑'));
    expect(firstSense('take'), contains('拿'));
    expect(firstSense('get'), contains('得到'));
    expect(firstSense('book'), contains('书'));
    expect(dict.lookup('book').$1!.translation, contains('预订'));
  });
}
