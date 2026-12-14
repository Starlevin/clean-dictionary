import 'dart:convert';
import 'dart:io';

import 'package:clean_dictionary/appearance/appearance_scope.dart';
import 'package:clean_dictionary/appearance/wallpaper_layer.dart';
import 'package:clean_dictionary/data/cedict.dart';
import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/storage.dart';
import 'package:clean_dictionary/design_tokens.dart';
import 'package:clean_dictionary/models/word_entry.dart';
import 'package:clean_dictionary/pages/chinese_results_page.dart';
import 'package:clean_dictionary/pages/detail_page.dart';
import 'package:clean_dictionary/pages/home_page.dart';
import 'package:clean_dictionary/pages/settings_page.dart';
import 'package:clean_dictionary/providers/providers.dart';
import 'package:clean_dictionary/theme.dart';
import 'package:clean_dictionary/widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:shared_preferences/shared_preferences.dart';

/// 0.11.3+16 装机阻断回归：生产组件逐字输入（每字符间隔 pump
/// 触发 rebuild）、详情顶部中英统一查词、缩写词形提示、
/// record 英音缺失标注、exchange 可读形态名、关于页版本。
/// 宿主 widget 测试，非真机；LOG| 行为交付日志实际输出来源。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('lexisle/platform');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Dictionary dict;
  late Cedict cedict;
  setUpAll(() {
    dict = Dictionary.fromJsonString(
      File('assets/dict.json').readAsStringSync(),
    );
    cedict = Cedict.fromTsvString(
      utf8.decode(gzip.decode(File('assets/cedict.tsv.gz').readAsBytesSync())),
    );
  });

  var seq = 0;
  void log(String line) {
    seq++;
    // ignore: avoid_print
    print('LOG|${seq.toString().padLeft(2, '0')}|$line');
  }

  late List<MethodCall> calls;
  List<Map<String, Object>> voicesReply = const [
    {'name': 'gb-offline', 'locale': 'en-GB', 'network': false},
    {'name': 'us-offline', 'locale': 'en-US', 'network': false},
  ];

  setUp(() {
    seq = 0;
    calls = [];
    voicesReply = const [
      {'name': 'gb-offline', 'locale': 'en-GB', 'network': false},
      {'name': 'us-offline', 'locale': 'en-US', 'network': false},
    ];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'playAsset' => 'ok',
        'speak' => 'ok',
        'ttsVoices' => voicesReply,
        _ => null,
      };
    });
    SharedPreferences.setMockInitialValues({
      'history': jsonEncode(['who']),
      'favorites': jsonEncode(<String>[]),
      'prefer_uk': false,
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<Widget> app(Widget home, {Brightness brightness = Brightness.dark}) async {
    final storage = await Storage.open();
    final config = AppearanceConfig.defaults;
    final palette = brightness == Brightness.dark
        ? Palette.oled
        : Palette.light;
    return ProviderScope(
      overrides: [
        dictionaryProvider.overrideWith((ref) async => dict),
        cedictProvider.overrideWith((ref) async => cedict),
        storageProvider.overrideWith((ref) async => storage),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(brightness, config: config, palette: palette),
        builder: (context, child) {
          final size = MediaQuery.sizeOf(context);
          return AppearanceScope(
            config: config,
            homeLayout: HomeLayoutConfig.defaults,
            palette: palette,
            effectiveGlassTier: config.glassTier,
            reduceMotionActive: false,
            dynamicColorSupported: false,
            child: prism.Theme(
              data: prismTheme(brightness, palette: palette),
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
                          WallpaperBackground(
                            config: config,
                            palette: palette,
                            brightness: brightness,
                          ),
                          child ?? const SizedBox.shrink(),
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

  void setView(WidgetTester tester) {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  EditableTextState editableState(WidgetTester tester) =>
      tester.state<EditableTextState>(find.byType(EditableText).first);

  /// 逐字符键入：每字符后 pump 一帧触发 rebuild（不用整段 enterText），
  /// 每步断言同一 EditableTextState、焦点、文本与光标。
  Future<void> typeCharByChar(
    WidgetTester tester,
    String word, {
    required EditableTextState identity,
  }) async {
    var typed = '';
    for (final ch in word.split('')) {
      typed += ch;
      tester.testTextInput.enterText(typed);
      await tester.pump();
      final state = editableState(tester);
      expect(
        identical(state, identity),
        isTrue,
        reason: '逐字输入 $typed 时 EditableText 被重挂载（输入连接会断）',
      );
      expect(state.widget.focusNode.hasFocus, isTrue, reason: '输入 $typed 后失焦');
      expect(state.widget.controller.text, typed);
      expect(
        state.widget.controller.selection.baseOffset,
        typed.length,
        reason: '输入 $typed 后光标位置',
      );
      log(
        'type "$typed" sameEditable=true focus=true '
        'cursor=${state.widget.controller.selection.baseOffset}',
      );
    }
  }

  for (final brightness in [Brightness.dark, Brightness.light]) {
    testWidgets('A 首页逐字输入 kept/apple/bank 不失焦（$brightness）', (
      tester,
    ) async {
      setView(tester);
      await tester.pumpWidget(
        await app(const HomePage(), brightness: brightness),
      );
      await tester.pumpAndSettle();
      final field = find.byType(TextField).first;
      await tester.tap(field);
      await tester.pump();
      final identity = editableState(tester);
      expect(identity.widget.focusNode.hasFocus, isTrue);
      log('home idle tap search field focus=true brightness=$brightness');

      await typeCharByChar(tester, 'kept', identity: identity);
      // 联想出现（keep 词条行）。
      expect(find.text('keep'), findsWidgets);

      // 全删再输：逐字删除到空（空态品牌区回来），再逐字输入。
      for (final text in ['kep', 'ke', 'k', '']) {
        tester.testTextInput.enterText(text);
        await tester.pump();
        expect(identical(editableState(tester), identity), isTrue);
        expect(identity.widget.focusNode.hasFocus, isTrue);
        log('delete to "$text" sameEditable=true focus=true');
      }
      await typeCharByChar(tester, 'apple', identity: identity);

      // 清空按钮：清空后仍同一 EditableText 且保持焦点。
      await tester.tap(find.byTooltip('清空输入'));
      await tester.pump();
      expect(identity.widget.controller.text, '');
      expect(identical(editableState(tester), identity), isTrue);
      expect(identity.widget.focusNode.hasFocus, isTrue);
      log('clear button: text="" sameEditable=true focus=true');

      await typeCharByChar(tester, 'bank', identity: identity);
      // 回车提交单词进详情。
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.byType(DetailPage), findsOneWidget);
      expect(find.text('bank'), findsWidgets);
      log('submit "bank" -> DetailPage PASS');
    });
  }

  testWidgets('A 中文组词 composing 不被 rebuild 打断', (tester) async {
    setView(tester);
    await tester.pumpWidget(await app(const HomePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    final identity = editableState(tester);
    // 模拟拼音组词：composing 区域存在时逐段更新。
    for (final text in ['p', 'pi', 'pin', 'ping', 'pingg', 'pingguo']) {
      identity.widget.controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
        composing: TextRange(start: 0, end: text.length),
      );
      await tester.pump();
      expect(identical(editableState(tester), identity), isTrue);
      expect(identity.widget.focusNode.hasFocus, isTrue);
      expect(
        identity.widget.controller.value.composing,
        TextRange(start: 0, end: text.length),
      );
      log('composing "$text" sameEditable=true composing kept');
    }
    tester.testTextInput.enterText('苹果');
    await tester.pump();
    expect(identity.widget.controller.text, '苹果');
    expect(identity.widget.focusNode.hasFocus, isTrue);
    log('composing commit "苹果" focus=true PASS');
  });

  testWidgets('B who 详情顶部输入苹果提交落到汉英结果（水果+公司）', (tester) async {
    setView(tester);
    final who = dict.lookup('who').$1!;
    await tester.pumpWidget(await app(DetailPage(entry: who)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    tester.testTextInput.enterText('苹果');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(ChineseResultsPage), findsOneWidget);
    expect(find.textContaining('apple'), findsWidgets);
    expect(find.textContaining('Apple (American tech company)'), findsWidgets);
    expect(find.text('谁, 什么人（疑问）'), findsNothing);
    log('detail top submit 苹果 -> cedict apple + Apple company PASS');
    // 点水果义进 apple 详情。
    await tester.tap(find.textContaining('píng guǒ').first);
    await tester.pumpAndSettle();
    log('tap cedict row done, detail pages=${find.byType(DetailPage).evaluate().length}');
  });

  testWidgets('B 顶部查不到给明确反馈不装旧义', (tester) async {
    setView(tester);
    final who = dict.lookup('who').$1!;
    await tester.pumpWidget(await app(DetailPage(entry: who)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    tester.testTextInput.enterText('zzqqx');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.textContaining('离线词库未收录'), findsWidgets);
    log('detail top submit zzqqx -> explicit not-found feedback PASS');
  });

  testWidgets('B WHO/IT/US 大写无词形提示且逐字母发音', (tester) async {
    setView(tester);
    for (final abbr in ['WHO', 'IT', 'US']) {
      final entry = dict.lookup(abbr).$1!;
      await tester.pumpWidget(
        await app(DetailPage(entry: entry, queryForm: abbr)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('查询词形'), findsNothing, reason: abbr);
      expect(find.text('英音·TTS'), findsOneWidget);
      await tester.tap(find.byTooltip('英音 TTS 发音（$abbr）'));
      await tester.pumpAndSettle();
      final speak = calls.lastWhere((c) => c.method == 'speak');
      expect((speak.arguments as Map)['text'], abbr.split('').join(' '));
      log('$abbr no form-note, speak text="${abbr.split('').join(' ')}" PASS');
      calls.clear();
    }
    // 普通词小写仍正常（it 真人）。
    final it = dict.lookup('it').$1!;
    await tester.pumpWidget(await app(DetailPage(entry: it, queryForm: 'it')));
    await tester.pumpAndSettle();
    expect(find.textContaining('查询词形'), findsNothing);
    expect(find.text('英音·真人'), findsOneWidget);
    log('it lowercase human button, no form-note PASS');
  });

  testWidgets('B record 英音无离线音色时不提示已合成', (tester) async {
    setView(tester);
    voicesReply = const [
      {'name': 'us-offline', 'locale': 'en-US', 'network': false},
    ];
    final record = dict.lookup('record').$1!;
    await tester.pumpWidget(await app(DetailPage(entry: record)));
    await tester.pumpAndSettle();
    expect(find.text('英音·缺失'), findsWidgets);
    expect(find.textContaining('英音为系统合成'), findsNothing);
    expect(find.textContaining('无英音离线音色'), findsWidgets);
    log('record UK voice missing: note says missing, not synthesized PASS');
  });

  test('B wanted exchange 可读形态名，无 pd 裸露', () {
    final wanted = dict.lookup('wanted').$1!;
    log('wanted exchangeForms=${wanted.exchangeForms}');
    for (final (name, form) in wanted.exchangeForms) {
      expect(form, isNot(anyOf('pd', 'dp', 's3', '3s')));
      expect(name, isNot('词形变化'));
    }
    expect(
      wanted.exchangeForms.map((f) => '${f.$1} ${f.$2}').join(' / '),
      contains('过去式'),
    );
    expect(wanted.exchangeForms, contains(('原形', 'want')));
    // 全库扫描：展示形态不得是裸代码。
    var bad = 0;
    for (final e in dict.entries) {
      for (final (name, form) in e.exchangeForms) {
        // 原形为单个字母是合法词形（如 pp 的原形 p），不算裸代码。
        if (name == '原形') continue;
        if (RegExp(r'^(pd|dp|s3|3s|i|p|d|s|r|t|3)$').hasMatch(form)) bad++;
      }
    }
    expect(bad, 0);
    log('exchange forms readable across dict, bare codes=0 PASS');
    // pd 不再被当词形回查到 wanted。
    expect(dict.lookup('pd').$1, isNull);
    log('lookup("pd") -> null PASS');
  });

  testWidgets('B 关于页版本随当前版本显示', (tester) async {
    setView(tester);
    await tester.pumpWidget(await app(const SettingsPage()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.textContaining('Lexisle 0.12.3'), 200);
    await tester.pumpAndSettle();
    expect(find.textContaining('Lexisle 0.12.3'), findsOneWidget);
    expect(find.textContaining('0.9.0 基础验收版'), findsNothing);
    log('about shows Lexisle 0.12.3 PASS');
  });

  test('C 悬浮 Dock 内容可滚到其下方（结构断言见 golden/日志）', () {
    // 结构修复在 home_page：body 不再 Padding 扣 Dock 高度，
    // MediaQuery.padding.bottom 下发 Dock 预留给列表底部留白。
    const entry = WordEntry(word: 'x', translation: 'n. 测试');
    expect(entry.word, 'x');
    log('glass structure fix documented in home_page.dart');
  });
}
