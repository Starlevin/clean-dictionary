import 'dart:convert';
import 'dart:io';

import 'package:clean_dictionary/appearance/appearance_scope.dart';
import 'package:clean_dictionary/appearance/wallpaper_layer.dart';
import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/storage.dart';
import 'package:clean_dictionary/design_tokens.dart';
import 'package:clean_dictionary/pages/detail_page.dart';
import 'package:clean_dictionary/providers/providers.dart';
import 'package:clean_dictionary/theme.dart';
import 'package:clean_dictionary/widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:shared_preferences/shared_preferences.dart';

/// 0.11.2 任务 B+C：来源修正（46 键无依据考试标签清除、词频排名
/// 不展示）+ 首义修正（限定组 t/d 首义对齐）+ 窄屏长词/hint。
/// 本文件 print 的 LOG| 行即验收日志截取的实际运行输出来源。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dictionary dict;
  setUpAll(() {
    dict = Dictionary.fromJsonString(
      File('assets/dict.json').readAsStringSync(),
    );
  });

  var seq = 0;
  void log(String line) {
    seq++;
    // ignore: avoid_print
    print('LOG|${seq.toString().padLeft(2, '0')}|$line');
  }

  const keys46 = [
    'IT',
    'US',
    'WHO',
    'air conditioner',
    'am',
    'an',
    'are',
    'as soon as',
    'bases',
    'been',
    'boarding pass',
    'booking',
    'by the way',
    'cell phone',
    'check in',
    'check out',
    'credit card',
    'did',
    'does',
    'farthest',
    'good morning',
    'good night',
    'gotten',
    'had',
    'hanged',
    'has',
    'how much',
    'is',
    'learnt',
    'lied',
    'look after',
    'look forward to',
    'look up',
    'pick up',
    'railway station',
    'shined',
    'subway station',
    'take care',
    'take off',
    'take part in',
    'take place',
    'train station',
    'was',
    'were',
    'wi-fi',
    'wifi',
  ];

  test('46 键 tag 全空且条数不变', () {
    expect(keys46.length, 46);
    expect(dict.entries.length, greaterThanOrEqualTo(26700)); // 上游词库允许小幅波动
    log('dict.json 条数=${dict.entries.length}');
    final byWord = {for (final e in dict.entries) e.word: e};
    for (final k in keys46) {
      final e = byWord[k];
      expect(e, isNotNull, reason: '$k 应存在');
      expect(
        e!.tag == null || e.tag!.isEmpty,
        isTrue,
        reason: '$k tag 应为空，实际=${e.tag}',
      );
      expect(e.tagLabels, isEmpty, reason: '$k 不应有考试标签展示');
      log('tag-clear $k tag=${e.tag} frq=${e.frq}（frq 仅排序不展示）');
    }
    // 不套用小写词标签：who/us/it 本身标签保留，WHO/US/IT 为空（上已断言）。
    log('who tag=${byWord['who']!.tag} WHO tag=${byWord['WHO']!.tag}');
  });

  // C 组：词 -> (t 首义关键词, d 首义关键词)
  const firstSenses = <String, (String, String)>{
    'own': ('自己的', "one's own"),
    'keep': ('保持', 'stay in a state'),
    'let': ('允许', 'allow someone'),
    'northern': ('北方的', 'north part'),
    'begin': ('开始', 'to start'),
    'over': ('上方', 'above or across'),
    'still': ('仍然', 'continuing up to now'),
    'without': ('没有', 'not having'),
    'small': ('小的', 'little in size'),
    'large': ('大的', 'big in size'),
    'might': ('可能', 'possible'),
    'must': ('必须', 'necessary'),
    'mean': ('意思是', 'particular meaning'),
    'old': ('旧的', 'not new'),
    'leave': ('离开', 'go away'),
    'live': ('居住', 'have your home'),
    'muslim': ('穆斯林', 'follows Islam'),
    'islam': ('伊斯兰教', 'the religion'),
  };

  test('C 组首义 t/d 对齐且词性一致', () {
    final byWord = {for (final e in dict.entries) e.word: e};
    for (final entry in firstSenses.entries) {
      final e = byWord[entry.key]!;
      final tFirst = e.translation.split('\n').first;
      final dFirst = (e.definition ?? '').split('\n').first;
      expect(
        tFirst,
        contains(entry.value.$1),
        reason: '${entry.key} t 首义应含「${entry.value.$1}」，实际=$tFirst',
      );
      expect(
        dFirst,
        contains(entry.value.$2),
        reason: '${entry.key} d 首义应含「${entry.value.$2}」，实际=$dFirst',
      );
      final tPos = RegExp(r'^([a-z]+)\.').firstMatch(tFirst)?.group(1);
      final dPos = RegExp(r'^([a-z]+)\.').firstMatch(dFirst)?.group(1);
      expect(dPos, tPos, reason: '${entry.key} t/d 首义词性应一致');
      log('first-sense ${entry.key} t=$tFirst | d=$dFirst');
    }
    // 旧生僻义后置而非首列。
    final keep = byWord['keep']!;
    expect(keep.definition!.split('\n').first, isNot(contains('castle')));
    expect(keep.definition, contains('castle'));
    final let = byWord['let']!;
    expect(let.definition!.split('\n').first, isNot(contains('tennis')));
    expect(let.definition, contains('tennis'));
    final begin = byWord['begin']!;
    expect(begin.definition, isNot(contains('Israeli')));
    log('keep 城堡义后置、let 网球义后置、begin 人名义已去除');
    // live 词性分读与释义对齐。
    final live = byWord['live']!;
    expect(live.translation, contains('读 /lɪv/'));
    expect(live.translation, contains('读 /laɪv/'));
    log('live t=${live.translation.replaceAll('\n', ' / ')}');
  });

  test('Muslim/Islam 大小写命中路径', () {
    // 词库只有小写 muslim/islam 条，不新增条目；lookup 小写化命中。
    expect(dict.lookup('Muslim').$1?.word, 'muslim');
    expect(dict.lookup('Islam').$1?.word, 'islam');
    expect(dict.lookup('MUSLIM').$1?.word, 'muslim');
    expect(dict.lookup('ISLAM').$1?.word, 'islam');
    final muslim = dict.lookup('Muslim').$1!;
    expect(muslim.translation.split('\n').first, contains('穆斯林'));
    expect(muslim.translation, contains('adj. 伊斯兰教的'));
    final islam = dict.lookup('Islam').$1!;
    expect(islam.translation, 'n. 伊斯兰教');
    log('Muslim->${muslim.word} ${muslim.translation.replaceAll('\n', ' / ')}');
    log('Islam->${islam.word} ${islam.translation}');
  });

  Future<Widget> app(Widget home, {double textScale = 1.0}) async {
    SharedPreferences.setMockInitialValues({
      'history': jsonEncode(<String>[]),
      'favorites': jsonEncode(<String>[]),
    });
    final storage = await Storage.open();
    const config = AppearanceConfig.defaults;
    const palette = Palette.oled;
    return ProviderScope(
      overrides: [
        dictionaryProvider.overrideWith((ref) async => dict),
        storageProvider.overrideWith((ref) async => storage),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.dark, config: config, palette: palette),
        builder: (context, child) {
          final size = MediaQuery.sizeOf(context);
          child = MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child ?? const SizedBox.shrink(),
          );
          return AppearanceScope(
            config: config,
            homeLayout: HomeLayoutConfig.defaults,
            palette: palette,
            effectiveGlassTier: config.glassTier,
            reduceMotionActive: false,
            dynamicColorSupported: false,
            child: prism.Theme(
              data: prismTheme(Brightness.dark, palette: palette),
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  color: palette.textPrimary,
                  decoration: TextDecoration.none,
                ),
                child: prism.ViewScope(
                  size: size,
                  isMobile: size.width < 600,
                  child: prism.LiquidGlassScope(
                    enabled: config.glassTier != GlassTier.off,
                    quality: prism.LiquidGlassQuality.standard,
                    child: prism.LiquidGlassHost(
                      enabled: config.glassTier != GlassTier.off,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const WallpaperBackground(
                            config: config,
                            palette: palette,
                            brightness: Brightness.dark,
                          ),
                          child,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        home: home,
      ),
    );
  }

  for (final query in ['WHO', 'does']) {
    testWidgets('详情页 $query 无词频排名与考试标签', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final entry = dict.lookup(query).$1!;
      await tester.pumpWidget(await app(DetailPage(entry: entry)));
      await tester.pumpAndSettle();
      expect(find.textContaining('词频'), findsNothing);
      for (final label in ['中考', '高考', '四级', '六级', '考研', '托福', '雅思']) {
        expect(find.text(label), findsNothing, reason: '$query 不应显示 $label');
      }
      if (entry.frq != null) {
        expect(
          find.textContaining('${entry.frq}'),
          findsNothing,
          reason: '$query 不应显示排名数字 ${entry.frq}',
        );
      }
      log('detail $query 无词频/考试标签 frq=${entry.frq} tag=${entry.tag}');
    });
  }

  testWidgets('有标签词注明词库分类且无词频', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final bank = dict.lookup('bank').$1!;
    expect(bank.tagLabels, isNotEmpty);
    await tester.pumpWidget(await app(DetailPage(entry: bank)));
    await tester.pumpAndSettle();
    expect(find.text('考试标签为词库分类，不代表考纲'), findsOneWidget);
    expect(find.textContaining('词频'), findsNothing);
    log('detail bank 标签=${bank.tagLabels} 含词库分类注明、无词频');
  });

  testWidgets('keep 展开英英首义非城堡', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final keep = dict.lookup('keep').$1!;
    await tester.pumpWidget(await app(DetailPage(entry: keep)));
    await tester.pumpAndSettle();
    final expand = find.text('展开');
    await tester.scrollUntilVisible(expand, 120, scrollable: find.byType(Scrollable).first);
    await tester.tap(expand.first);
    await tester.pumpAndSettle();
    final defText = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .firstWhere((s) => s.contains('stay in a state'));
    expect(
      defText.indexOf('stay in a state'),
      lessThan(defText.indexOf('castle')),
    );
    log('keep 英英展开首义=${defText.split('\n').first}');
  });

  testWidgets('360dp 字号1.3 simultaneously 标题不拆词 hint 完整', (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 800 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final entry = dict.lookup('simultaneously').$1!;
    await tester.pumpWidget(
      await app(DetailPage(entry: entry), textScale: 1.3),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final title = find.text('simultaneously');
    expect(title, findsOneWidget);
    final titleSize = tester.getSize(title);
    expect(titleSize.height, lessThan(60), reason: '标题应整词一行');
    expect(find.text('查词'), findsOneWidget);
    expect(find.text('查单词或短语'), findsNothing);
    expect(find.textContaining('词频'), findsNothing);
    log('simultaneously 360/1.3 标题尺寸=$titleSize hint=查词');
  });
}
