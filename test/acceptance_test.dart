import 'dart:convert';
import 'dart:io';

import 'package:clean_dictionary/data/cedict.dart';
import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/examples.dart';
import 'package:clean_dictionary/data/pronunciation.dart';
import 'package:clean_dictionary/data/storage.dart';
import 'package:clean_dictionary/design_tokens.dart';
import 'package:clean_dictionary/models/word_entry.dart';
import 'package:clean_dictionary/pages/detail_page.dart';
import 'package:clean_dictionary/pages/home_page.dart';
import 'package:clean_dictionary/providers/providers.dart';
import 'package:clean_dictionary/theme.dart';
import 'package:clean_dictionary/widgets/glass.dart';
import 'package:clean_dictionary/widgets/word_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:shared_preferences/shared_preferences.dart';

/// 基础验收版（0.7.0，无 AI）逐项实测：
/// 数据层用真实 assets/dict.json，界面层用 widget 测试。
void main() {
  late Dictionary dict;

  setUpAll(() {
    dict = Dictionary.fromJsonString(
      File('assets/dict.json').readAsStringSync(),
    );
  });

  group('数据层验收（真实词库）', () {
    test('tomato 英美双口音 IPA', () {
      final variants = ipaVariantsFor('tomato')!;
      expect(variants.single.uk, 'təˈmɑːtəʊ');
      expect(variants.single.us, 'təˈmeɪtoʊ');
      expect(dict.lookup('tomato').$1, isNotNull);
    });

    test('record 名词/动词重音区分（英美对应）', () {
      final variants = ipaVariantsFor('record')!;
      expect(variants.length, 2);
      expect(variants[0].posLabel, 'n.');
      expect(variants[0].uk, 'ˈrekɔːd');
      expect(variants[0].us, 'ˈrekərd');
      expect(variants[1].posLabel, 'v.');
      expect(variants[1].uk, 'rɪˈkɔːd');
      expect(variants[1].us, 'rɪˈkɔːrd');
    });

    test('went 词形回查 go', () {
      final (entry, viaLemma) = dict.lookup('went');
      expect(entry?.word, 'go');
      expect(viaLemma, isTrue);
    });

    test('bank / 银行双向', () {
      expect(dict.lookup('bank').$1?.translation, contains('银行'));
      final hits = dict.searchChinese('银行');
      expect(hits.map((e) => e.word), contains('bank'));
    });

    test('短语 take off / look up 整条核义、according to 有条目', () {
      final takeOff = dict.lookupPhrase('take off');
      expect(takeOff, isNotNull);
      expect(takeOff!.translation, contains('起飞'));
      expect(takeOff.translation, contains('脱下'));
      final lookUp = dict.lookupPhrase('look up');
      expect(lookUp, isNotNull);
      expect(lookUp!.translation, contains('查阅'));
      expect(dict.lookupPhrase('according to'), isNotNull);
      // 无条目短语仍回退逐词对照（lookupPhrase 为 null）。
      expect(dict.lookupPhrase('take apart'), isNull);
    });

    test('children 词形不含误列的 childrens', () {
      final children = dict.lookup('children').$1!;
      expect(children.exchange, isNot(contains('childrens')));
      expect(
        children.exchangeForms.map((f) => f.$2),
        isNot(contains('childrens')),
      );
      // child 的复数仍是 children，children 回查 child。
      expect(dict.lookup('child').$1!.exchange, contains('s:children'));
    });

    test('例句绑定词条：serendipity 无例句不挂 abandon 的', () {
      expect(examplesFor('serendipity'), isEmpty);
      expect(examplesFor('abandon').first.en, contains('abandon'));
    });

    test('联想纠错：前缀联想与拼写建议', () {
      expect(dict.suggest('aban').map((e) => e.word), contains('abandon'));
      expect(dict.similar('abandn').map((e) => e.word), contains('abandon'));
    });

    test('离线双语例句覆盖与双语完整性', () {
      expect(kExamples.length, greaterThanOrEqualTo(400));
      for (final entry in kExamples.entries) {
        expect(dict.lookup(entry.key).$1, isNotNull, reason: entry.key);
        for (final ex in entry.value) {
          expect(ex.en, isNotEmpty);
          expect(ex.zh, matches(RegExp(r'[一-鿿]')));
        }
      }
      expect(examplesFor('bank').length, 2);
      expect(examplesFor('tomato').single.zh, contains('番茄'));
    });

    test('IPA 差异表规模与完整性', () {
      expect(kIpaVariants.length, greaterThanOrEqualTo(130));
      for (final entry in kIpaVariants.entries) {
        expect(dict.lookup(entry.key).$1, isNotNull, reason: entry.key);
        for (final v in entry.value) {
          expect(v.uk, isNotEmpty);
          expect(v.us, isNotEmpty);
        }
      }
    });
  });

  group('CC-CEDICT 汉英完整索引', () {
    late Cedict cedict;
    late int loadMillis;
    setUpAll(() {
      // 冷启首查路径：gzip 解压 + TSV 解析 + 简繁双索引构建。
      final sw = Stopwatch()..start();
      cedict = Cedict.fromTsvString(
        utf8.decode(
          gzip.decode(File('assets/cedict.tsv.gz').readAsBytesSync()),
        ),
      );
      // 首次汉英查询（精确命中）。
      cedict.search('火车站');
      final sw2 = Stopwatch()..start();
      cedict.search('站');
      // ignore: avoid_print
      print('CC-CEDICT 包含匹配单查耗时: ${sw2.elapsedMilliseconds}ms');
      loadMillis = sw.elapsedMilliseconds;
      // ignore: avoid_print
      print('CC-CEDICT 完整索引首查耗时: ${loadMillis}ms');
    });

    test('全量规模与银行条目（简繁/拼音/英文义）', () {
      expect(cedict.entries.length, greaterThanOrEqualTo(125500));
      expect(loadMillis, lessThan(3000), reason: '首查耗时 ${loadMillis}ms');
      final hits = cedict.search('银行');
      expect(hits.first.simplified, '银行');
      expect(hits.first.traditional, '銀行');
      expect(hits.first.pinyinMarks, 'yín háng');
      expect(hits.first.senses, contains('bank'));
      // 繁体也能查。
      expect(cedict.search('銀行').first.simplified, '银行');
    });

    test('同形多义保留：行 三个读音全列不覆写', () {
      final hits = cedict
          .search('行')
          .where((e) => e.simplified == '行')
          .toList();
      expect(
        hits.map((e) => e.pinyin),
        containsAll(['hang2', 'heng2', 'xing2']),
      );
    });

    test('回归词完整词条：火车站/地铁站/早上好/你好/考研/上课/外卖/脱掉', () {
      const expected = {
        '火车站': 'train station',
        '地铁站': 'subway station',
        '早上好': 'Good morning',
        '你好': 'hello',
        '考研': 'graduate program',
        '上课': 'to go to class',
        '外卖': 'takeout',
        '脱掉': 'to take off',
      };
      for (final e in expected.entries) {
        final hits = cedict.search(e.key);
        expect(hits, isNotEmpty, reason: e.key);
        expect(hits.first.simplified, e.key, reason: '${e.key} 应精确命中本条');
        expect(hits.first.senses, contains(e.value), reason: e.key);
      }
      // 繁体同样命中。
      expect(cedict.search('火車站').first.simplified, '火车站');
      expect(cedict.search('脫掉').first.simplified, '脱掉');
    });

    test('手机反查有本条，不只是苹果手机', () {
      final hits = cedict.search('手机');
      expect(hits.first.simplified, '手机');
      expect(hits.first.senses, contains('cell phone'));
      expect(hits.first.senses, contains('mobile phone'));
    });

    test('拼音声调转换', () {
      expect(pinyinToMarks('yin2 hang2'), 'yín háng');
      expect(pinyinToMarks('lu:4 se4'), 'lǜ sè');
      expect(pinyinToMarks('ma5'), 'ma');
      expect(pinyinToMarks('Zhong1 guo2'), 'Zhōng guó');
    });
  });

  group('存储层验收（退出重启/覆盖升级保留）', () {
    test('收藏与历史写入后重开存储仍在', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await Storage.open();
      await storage.toggleFavorite('bank');
      await storage.toggleFavorite('tomato');
      await storage.addHistory('bank');
      await storage.addHistory('record');
      await storage.setPreferUk(true);

      // 模拟退出重启：只保留落盘的原始键值，重新打开存储。
      final prefs = await SharedPreferences.getInstance();
      final persisted = <String, Object>{
        for (final key in prefs.getKeys()) key: prefs.get(key)!,
      };
      SharedPreferences.setMockInitialValues(persisted);
      await prefs.reload();
      final reopened = await Storage.open();
      expect(reopened.favorites, ['tomato', 'bank']);
      expect(reopened.history, ['record', 'bank']);
      expect(reopened.preferUk, isTrue);
      // 覆盖升级同理：包名/签名不变时系统保留同一份 SharedPreferences，
      // 键名未改动，旧数据直接可读（签名一致性另行验签）。
      expect(persisted.keys, containsAll(['favorites', 'history']));
    });
  });

  group('界面验收（widget）', () {
    Future<Widget> app(Widget home) async {
      SharedPreferences.setMockInitialValues({
        'history': jsonEncode(['bank']),
        'favorites': jsonEncode(['tomato']),
        'prefer_uk': false,
      });
      final storage = await Storage.open();
      return ProviderScope(
        overrides: [
          dictionaryProvider.overrideWith((ref) async => dict),
          storageProvider.overrideWith((ref) async => storage),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.light),
          builder: (context, child) {
            final size = MediaQuery.sizeOf(context);
            return prism.Theme(
              data: prismTheme(Brightness.light, palette: Palette.light),
              child: prism.ViewScope(
                size: size,
                isMobile: size.width < 600,
                child: prism.LiquidGlassScope(
                  enabled: true,
                  quality: prism.LiquidGlassQuality.standard,
                  child: prism.LiquidGlassHost(
                    enabled: true,
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            );
          },
          home: home,
        ),
      );
    }

    testWidgets('首页无 AI 入口文案', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(await app(const HomePage()));
      await tester.pumpAndSettle();
      expect(find.textContaining('AI 助手'), findsNothing);
      expect(find.textContaining('AI 模式'), findsNothing);
      expect(find.textContaining('AI 对话'), findsNothing);
      expect(find.textContaining('提示词'), findsNothing);
      expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);
    });

    testWidgets('tomato 详情双口音 IPA + 真人标注 + 双语例句', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final entry = dict.lookup('tomato').$1!;
      await tester.pumpWidget(await app(DetailPage(entry: entry)));
      await tester.pumpAndSettle();
      expect(find.text('/təˈmɑːtəʊ/'), findsOneWidget);
      expect(find.text('/təˈmeɪtoʊ/'), findsOneWidget);
      // tomato 英美都有随包真人录音，按钮标真人不标 TTS。
      expect(find.text('英音·真人'), findsOneWidget);
      expect(find.text('美音·真人'), findsOneWidget);
      expect(find.text('I like tomato soup.'), findsOneWidget);
      expect(find.text('我喜欢番茄汤。'), findsOneWidget);
    });

    testWidgets('record 详情名/动分行', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final entry = dict.lookup('record').$1!;
      await tester.pumpWidget(await app(DetailPage(entry: entry)));
      await tester.pumpAndSettle();
      expect(find.text('/ˈrekɔːd/'), findsOneWidget);
      expect(find.text('/rɪˈkɔːd/'), findsOneWidget);
      expect(find.text('/ˈrekərd/'), findsOneWidget);
      expect(find.text('/rɪˈkɔːrd/'), findsOneWidget);
    });

    testWidgets('serendipity 详情无例句区（不误挂 abandon 例句）', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final entry = dict.lookup('serendipity').$1!;
      await tester.pumpWidget(await app(DetailPage(entry: entry)));
      await tester.pumpAndSettle();
      expect(find.text('例句'), findsNothing);
      expect(find.textContaining('abandon the car'), findsNothing);
    });

    testWidgets('表外词单一音标不冒充双口音', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      const entry = WordEntry(
        word: 'abandon',
        translation: 'vt. 放弃',
        phonetic: 'əˈbændən',
      );
      await tester.pumpWidget(await app(const DetailPage(entry: entry)));
      await tester.pumpAndSettle();
      expect(find.text('/əˈbændən/'), findsOneWidget);
      expect(find.text('离线词库单一音标，未区分英美读法'), findsOneWidget);
    });

    testWidgets('复制单词与释义真实写剪贴板', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final entry = dict.lookup('bank').$1!;
      await tester.pumpWidget(await app(DetailPage(entry: entry)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('复制单词'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('复制释义'));
      // 第一条 snackbar 先播完，第二条才出现。
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(copied.first, 'bank');
      expect(copied.last, contains('银行'));
      expect(find.text('释义已复制'), findsOneWidget);
    });

    testWidgets('查词进详情再返回恢复搜索词（原位返回）', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(await app(const HomePage()));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'bank');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(WordRow).first);
      await tester.pumpAndSettle();
      expect(find.byType(DetailPage), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.byType(DetailPage), findsNothing);
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.controller?.text, 'bank');
    });
  });
}
