import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:clean_dictionary/appearance/appearance_scope.dart';
import 'package:clean_dictionary/appearance/wallpaper_layer.dart';
import 'package:clean_dictionary/data/cedict.dart';
import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/examples.dart';
import 'package:clean_dictionary/data/pronunciation.dart';
import 'package:clean_dictionary/data/storage.dart';
import 'package:clean_dictionary/design_tokens.dart';
import 'package:clean_dictionary/pages/detail_page.dart';
import 'package:clean_dictionary/pages/home_page.dart';
import 'package:clean_dictionary/providers/providers.dart';
import 'package:clean_dictionary/theme.dart';
import 'package:clean_dictionary/widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:shared_preferences/shared_preferences.dart';

/// 0.11.1+14 收尾验证：真实 Flutter 组件点击（DetailPage/HomePage
/// 生产组件），只在系统边界 mock MethodChannel（lexisle/platform）。
/// 本文件 print 的 LOG| 行即交付日志截取的实际运行输出来源。
/// 非真机、未试听：宿主 widget 测试不产生真实声音，
/// 断言的是通道参数、次序与降级路径。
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

  // ---- 系统边界 mock：记录每次通道调用的次序与参数 ----
  late List<MethodCall> calls;
  String speakReply = 'ok';
  String playReply = 'ok';
  List<Map<String, Object>> voicesReply = const [
    {'name': 'gb-offline', 'locale': 'en-GB', 'network': false},
    {'name': 'us-offline', 'locale': 'en-US', 'network': false},
  ];

  void installMock() {
    calls = [];
    speakReply = 'ok';
    playReply = 'ok';
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final a = call.arguments;
      log(
        'channel call #${calls.length} method=${call.method} '
        'args=${a is Map ? a.entries.map((e) => '${e.key}=${e.value}').join(' ') : a}',
      );
      return switch (call.method) {
        'playAsset' => playReply,
        'speak' => speakReply,
        'ttsVoices' => voicesReply,
        _ => null,
      };
    });
  }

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

  Future<void> openDetail(WidgetTester tester, String query) async {
    final entry = dict.lookup(query).$1!;
    await tester.pumpWidget(await app(DetailPage(entry: entry)));
    await tester.pumpAndSettle();
    log('open DetailPage query=$query entry=${entry.word}');
  }

  Future<void> tapTooltip(WidgetTester tester, String tooltip) async {
    final finder = find.byTooltip(tooltip);
    expect(finder, findsOneWidget, reason: tooltip);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
    log('tap tooltip="$tooltip"');
  }

  MethodCall lastCall(String method) =>
      calls.lastWhere((c) => c.method == method);

  setUp(() {
    seq = 0;
    installMock();
    SharedPreferences.setMockInitialValues({
      'history': jsonEncode(['abandon', 'record']),
      'favorites': jsonEncode(['serendipity']),
      'prefer_uk': false,
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  testWidgets('apple 英→美真人切换（生产组件点击）', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await openDetail(tester, 'apple');
    expect(find.text('英音·真人'), findsOneWidget);
    expect(find.text('美音·真人'), findsOneWidget);
    await tapTooltip(tester, '英音真人录音（apple）');
    var a = lastCall('playAsset').arguments as Map;
    expect(a['asset'], 'assets/audio/En-uk-apple.ogg');
    expect(a['volume'], 0.75);
    log('assert apple UK asset=${a['asset']} volume=${a['volume']} PASS');
    await tapTooltip(tester, '美音真人录音（apple）');
    a = lastCall('playAsset').arguments as Map;
    expect(a['asset'], 'assets/audio/En-us-apple.ogg');
    expect(a['volume'], 1.0);
    log('assert apple US asset=${a['asset']} volume=${a['volume']} PASS');
    expect(calls.where((c) => c.method == 'speak'), isEmpty);
    log('assert no TTS speak call for apple PASS');
  });

  testWidgets('it 真人 vs IT 逐字母 TTS（生产组件点击）', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await openDetail(tester, 'it');
    await tapTooltip(tester, '英音真人录音（it）');
    expect(
      (lastCall('playAsset').arguments as Map)['asset'],
      'assets/audio/En-uk-it.ogg',
    );
    await tapTooltip(tester, '美音真人录音（it）');
    expect(
      (lastCall('playAsset').arguments as Map)['asset'],
      'assets/audio/En-us-it.ogg',
    );
    log('assert it UK/US human assets PASS');

    calls.clear();
    await openDetail(tester, 'IT');
    expect(find.text('英音·TTS'), findsOneWidget);
    expect(find.text('美音·TTS'), findsOneWidget);
    await tapTooltip(tester, '英音 TTS 发音（IT）');
    var a = lastCall('speak').arguments as Map;
    expect(a['text'], 'I T');
    expect(a['locale'], 'en-GB');
    await tapTooltip(tester, '美音 TTS 发音（IT）');
    a = lastCall('speak').arguments as Map;
    expect(a['text'], 'I T');
    expect(a['locale'], 'en-US');
    expect(calls.where((c) => c.method == 'playAsset'), isEmpty);
    log('assert IT speak text="I T" locales=en-GB,en-US no playAsset PASS');
  });

  testWidgets('record 美名动不同文件 + 英音 TTS 上下文消歧', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await openDetail(tester, 'record');
    // 名/动标识：英美每组各一份，共 2 名词 + 2 动词。
    expect(find.text('名词'), findsNWidgets(2));
    expect(find.text('动词'), findsNWidgets(2));
    expect(find.textContaining('系统合成'), findsOneWidget);
    expect(find.textContaining('重音未真机核验'), findsOneWidget);
    log('assert record pos chips noun x2 verb x2 + TTS note visible PASS');

    // 美音名/动：两个真人按钮（tooltip 相同，按出现次序点）。
    final usButtons = find.byTooltip('美音真人录音（record）');
    expect(usButtons, findsNWidgets(2));
    await tester.ensureVisible(usButtons.at(0));
    await tester.tap(usButtons.at(0));
    await tester.pumpAndSettle();
    log('tap record US button[0] (noun row)');
    expect(
      (lastCall('playAsset').arguments as Map)['asset'],
      'assets/audio/En-us-record-noun.ogg',
    );
    await tester.ensureVisible(usButtons.at(1));
    await tester.tap(usButtons.at(1));
    await tester.pumpAndSettle();
    log('tap record US button[1] (verb row)');
    expect(
      (lastCall('playAsset').arguments as Map)['asset'],
      'assets/audio/En-us-record-verb.ogg',
    );
    log('assert record US noun/verb different assets PASS');

    // 英音无真人：TTS 上下文消歧，名/动文本不同。
    // 先回滚到顶部，避免音标行被浮动工具栏遮挡点不到。
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    final ukButtons = find.byTooltip('英音 TTS 发音（record）');
    expect(ukButtons, findsNWidgets(2));
    await tester.ensureVisible(ukButtons.at(0));
    await tester.tap(ukButtons.at(0));
    await tester.pumpAndSettle();
    log('tap record UK button[0] (noun row)');
    var a = lastCall('speak').arguments as Map;
    expect(a['text'], 'the record');
    expect(a['locale'], 'en-GB');
    await tester.ensureVisible(ukButtons.at(1));
    await tester.tap(ukButtons.at(1));
    await tester.pumpAndSettle();
    log('tap record UK button[1] (verb row)');
    a = lastCall('speak').arguments as Map;
    expect(a['text'], 'to record');
    expect(a['locale'], 'en-GB');
    log('assert record UK TTS text noun="the record" verb="to record" '
        'locale=en-GB PASS (system synthesis, stress NOT verified)');
  });

  testWidgets('tomato 两口音真人（生产组件点击）', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await openDetail(tester, 'tomato');
    await tapTooltip(tester, '英音真人录音（tomato）');
    expect(
      (lastCall('playAsset').arguments as Map)['asset'],
      'assets/audio/GB-tomato-filtered.wav',
    );
    await tapTooltip(tester, '美音真人录音（tomato）');
    expect(
      (lastCall('playAsset').arguments as Map)['asset'],
      'assets/audio/En-us-tomato.ogg',
    );
    log('assert tomato UK=GB-tomato-filtered.wav US=En-us-tomato.ogg PASS');
  });

  testWidgets('无匹配本地语音：标缺失、不偷换地区、不联网', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // 引擎只有美音离线 + 英音联网音色：英音应判缺失。
    voicesReply = const [
      {'name': 'gb-network', 'locale': 'en-GB', 'network': true},
      {'name': 'us-offline', 'locale': 'en-US', 'network': false},
    ];
    speakReply = 'missing';
    await openDetail(tester, 'banana');
    expect(find.text('英音·缺失'), findsOneWidget);
    expect(find.text('美音·TTS'), findsOneWidget);
    log('assert banana UK label=英音·缺失 US label=美音·TTS PASS');
    calls.clear();
    await tapTooltip(tester, '英音无真人录音且本机无离线音色');
    expect(find.textContaining('未发声'), findsOneWidget);
    expect(calls, isEmpty);
    log('assert tap missing UK: snackbar shown, zero channel calls PASS');

    // 通道层：speak 返回 missing 时不改 locale 重试、不换地区。
    final p = Pronouncer();
    final r = await p.pronounce('banana', uk: true);
    expect(r.kind, PronunciationKind.missing);
    expect(r.status, SpeakStatus.missing);
    final speakCalls = calls.where((c) => c.method == 'speak').toList();
    expect(speakCalls, hasLength(1));
    expect((speakCalls.single.arguments as Map)['locale'], 'en-GB');
    log('assert pronounce banana uk -> kind=missing, single speak '
        'locale=en-GB, no en-US retry PASS');
  });

  testWidgets('连续点击 + 旧完成回调不打断新音', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await openDetail(tester, 'apple');
    final p = Pronouncer();
    final r1 = await p.pronounce('apple', uk: true);
    expect(r1.kind, PronunciationKind.human);
    expect(p.playingAsset, 'assets/audio/En-uk-apple.ogg');
    final r2 = await p.pronounce('apple', uk: false);
    expect(r2.kind, PronunciationKind.human);
    expect(p.playingAsset, 'assets/audio/En-us-apple.ogg');
    log('rapid switch playingAsset=${p.playingAsset}');

    // 模拟原生迟到的旧播放完成回调（带旧资产路径）。
    const codec = StandardMethodCodec();
    await messenger.handlePlatformMessage(
      'lexisle/platform',
      codec.encodeMethodCall(
        const MethodCall('audioCompleted', 'assets/audio/En-uk-apple.ogg'),
      ),
      (_) {},
    );
    expect(p.playingAsset, 'assets/audio/En-us-apple.ogg');
    log('assert stale audioCompleted(En-uk-apple) ignored, '
        'playingAsset still En-us-apple PASS');

    // 新播放自己的完成回调才清标记。
    await messenger.handlePlatformMessage(
      'lexisle/platform',
      codec.encodeMethodCall(
        const MethodCall('audioCompleted', 'assets/audio/En-us-apple.ogg'),
      ),
      (_) {},
    );
    expect(p.playingAsset, isNull);
    log('assert audioCompleted(En-us-apple) clears playingAsset PASS');

    // 组件连点同一按钮：每次都发 playAsset（重播），不叠加 speak。
    calls.clear();
    await tapTooltip(tester, '美音真人录音（apple）');
    await tapTooltip(tester, '美音真人录音（apple）');
    final plays = calls.where((c) => c.method == 'playAsset').toList();
    expect(plays, hasLength(2));
    expect(calls.where((c) => c.method == 'speak'), isEmpty);
    log('assert double tap same button -> 2 playAsset calls, 0 speak PASS');
  });

  testWidgets('失败路径：资产播放失败退 TTS 并标类型', (tester) async {
    playReply = 'error';
    final p = Pronouncer();
    final r = await p.pronounce('apple', uk: false);
    expect(r.kind, PronunciationKind.tts);
    expect(r.status, SpeakStatus.ok);
    expect(calls.map((c) => c.method).toList(), ['playAsset', 'speak']);
    final a = calls.last.arguments as Map;
    expect(a['text'], 'apple');
    expect(a['locale'], 'en-US');
    log('assert playAsset=error -> fallback speak text=apple '
        'locale=en-US kind=tts PASS');

    // TTS 引擎不可用：unavailable，不冒充已发声。
    speakReply = 'unavailable';
    final r2 = await p.pronounce('banana', uk: false);
    expect(r2.status, SpeakStatus.unavailable);
    expect(r2.kind, PronunciationKind.missing);
    log('assert speak=unavailable -> status=unavailable kind=missing PASS');
  });

  testWidgets('重建页面后历史与收藏保留', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // 详情页收藏 apple（生产组件点击）。
    await openDetail(tester, 'apple');
    // 收藏钮是玻璃钮（Semantics label），按无障碍标签点击。
    final favButton = find.bySemanticsLabel('加入生词本');
    expect(favButton, findsOneWidget);
    await tester.tap(favButton);
    await tester.pumpAndSettle();
    log('tap semantics label="加入生词本"');
    var storage = await Storage.open();
    expect(storage.favorites, containsAll(['serendipity', 'apple']));
    expect(storage.history, ['abandon', 'record']);
    log('after favorite tap favorites=${storage.favorites} '
        'history=${storage.history}');

    // 销毁整棵组件树后重建（模拟退出重启的宿主等价路径）。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    storage = await Storage.open();
    expect(storage.favorites, containsAll(['serendipity', 'apple']));
    expect(storage.history, ['abandon', 'record']);
    log('after rebuild storage favorites=${storage.favorites} '
        'history=${storage.history} PASS');

    await tester.pumpWidget(await app(const HomePage()));
    await tester.pumpAndSettle();
    for (var i = 0;
        i < 10 && find.text('最近查询').evaluate().isEmpty;
        i++) {
      await tester.drag(
        find.byType(ListView).first,
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
    }
    expect(find.text('最近查询'), findsOneWidget);
    // 最近查询默认显示最近三条，词行直接出现。
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recent-abandon')), findsOneWidget);
    log('assert home recent module shows abandon after rebuild PASS');
  });

  group('浅色对比度（WCAG 相对亮度）', () {
    double ratio(Color fg, Color bg) {
      double lum(Color c) {
        double f(double v) =>
            v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4) as double;
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
      }

      final a = lum(fg), b = lum(bg);
      return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
    }

    test('浅色小字/提示/品牌色在各底色 ≥4.5:1', () {
      const p = Palette.light;
      final bgs = <String, Color>{
        'background #FAF8F3': p.background,
        'surface #FFFFFF': p.surface,
        'surfaceAlt #F1EEE6': p.surfaceAlt,
        'hintCard #FDFCF7': const Color(0xFFFDFCF7),
        'brandSoft': p.brandSoft,
      };
      for (final fg in <String, Color>{
        'textTertiary': p.textTertiary,
        'textSecondary': p.textSecondary,
        'brand': p.brand,
      }.entries) {
        for (final bg in bgs.entries) {
          final r = ratio(fg.value, bg.value);
          log('contrast ${fg.key} on ${bg.key} = ${r.toStringAsFixed(2)}:1');
          expect(r, greaterThanOrEqualTo(4.5),
              reason: '${fg.key} on ${bg.key}');
        }
      }
      // onBrand 白字在品牌底上同样达标。
      final r = ratio(p.onBrand, p.brand);
      log('contrast onBrand on brand = ${r.toStringAsFixed(2)}:1');
      expect(r, greaterThanOrEqualTo(4.5));
    });
  });

  group('词义细节（随包 dict.json 实测）', () {
    test('apple 普通义与 bad apple 习语分开', () {
      final apple = dict.lookup('apple').$1!;
      expect(apple.translation, contains('苹果'));
      expect(apple.translation, isNot(contains('家伙')));
      final bad = dict.lookupPhrase('bad apple')!;
      expect(bad.translation, contains('害群之马'));
      expect(examplesFor('bad apple'), isNotEmpty);
      log('apple t="${apple.translation.replaceAll('\n', ' / ')}" '
          'bad apple t="${bad.translation}" PASS');
    });

    test('缩写汉义/人称/例句 + 直弯撇号一致', () {
      final cases = <String, String>{
        "hasn't": 'he/she/it',
        "haven't": 'I/you/we/they',
        "wouldn't": 'would not',
        "that's": 'that is',
      };
      cases.forEach((w, needle) {
        final e = dict.lookup(w).$1!;
        expect(e.translation, contains(needle), reason: w);
        expect(e.translation, contains(RegExp(r'[一-鿿]')), reason: w);
        expect(examplesFor(w), isNotEmpty, reason: '$w 例句');
        final curly = w.replaceAll("'", '’');
        expect(dict.lookup(curly).$1!.word, w, reason: curly);
        expect(dict.suggest(curly).map((e) => e.word), contains(w),
            reason: 'suggest $curly');
        expect(examplesFor(curly), isNotEmpty, reason: 'examples $curly');
        log('$w t="${e.translation.replaceAll('\n', ' / ')}" '
            'curly $curly hit PASS');
      });
    });

    test('音标逐词校对（单一音标，不冒充英美）', () {
      final cases = <String, String>{
        'muslim': 'ˈmʊzlɪm',
        'overdraft': 'ˈəʊvədrɑːft',
        'simultaneously': 'ˌsɪməlˈteɪniəsli',
        'axe': 'æks',
        'cosy': 'ˈkəʊzi',
        'credentials': 'krɪˈdenʃəlz',
        'muted': 'ˈmjuːtɪd',
      };
      cases.forEach((w, p) {
        expect(dict.lookup(w).$1!.phonetic, p, reason: w);
        log('$w phonetic=/$p/ PASS');
      });
    });
  });
}
