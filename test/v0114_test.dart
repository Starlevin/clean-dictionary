import 'dart:convert';
import 'dart:io';

import 'package:clean_dictionary/appearance/appearance_scope.dart';
import 'package:clean_dictionary/appearance/wallpaper_layer.dart';
import 'package:clean_dictionary/data/cedict.dart';
import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/storage.dart';
import 'package:clean_dictionary/design_tokens.dart';
import 'package:clean_dictionary/data/examples.dart';
import 'package:clean_dictionary/data/pronunciation.dart';
import 'package:clean_dictionary/pages/detail_page.dart';
import 'package:clean_dictionary/pages/not_found_page.dart';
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

/// 0.11.4+17 装机收口：28 组日常/学术直查、未命中常驻状态、
/// 首页物理回车提交、窄屏大字号按钮。宿主 widget 测试，非真机；
/// LOG| 行为交付日志实际输出来源。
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


  // ---- A 数据直查：28 组逐项 lookup/suggest/例句/音标 ----
  test('A 28 组直查命中准确义，不落近拼', () {
    final cases = <String, (String, String)>{
      // 查询 -> (词条词, 中文首义须含)
      'online': ('online', '在线'),
      'offline': ('offline', '离线'),
      'Internet': ('internet', '互联网'),
      'internet': ('internet', '互联网'),
      'e-mail': ('email', '电子邮件'),
      'email': ('email', '电子邮件'),
      'smartphone': ('smartphone', '智能手机'),
      'laptop': ('laptop', '笔记本电脑'),
      'download': ('download', '下载'),
      'upload': ('upload', '上传'),
      'app': ('app', '应用程序'),
      'username': ('username', '用户名'),
      'URL': ('URL', '网址'),
      'url': ('URL', '网址'),
      'Bluetooth': ('bluetooth', '蓝牙'),
      'bluetooth': ('bluetooth', '蓝牙'),
      'VPN': ('VPN', '虚拟专用网络'),
      'vpn': ('VPN', '虚拟专用网络'),
      'AI': ('AI', '人工智能'),
      'ai': ('AI', '人工智能'),
      'streaming': ('streaming', '流媒体'),
      'factorial': ('factorial', '阶乘'),
      'globalization': ('globalization', '全球化'),
      'globalisation': ('globalization', '全球化'),
      'solute': ('solute', '溶质'),
      'conduction': ('conduction', '传导'),
    };
    for (final e in cases.entries) {
      final (entry, viaLemma) = dict.lookup(e.key);
      expect(entry, isNotNull, reason: '${e.key} 应直查命中');
      expect(entry!.word, e.value.$1, reason: '${e.key} 词条词');
      expect(entry.translation, contains(e.value.$2), reason: '${e.key} 首义');
      expect(entry.tag, isNull, reason: '${e.key} 无考试标签');
      expect(entry.phonetic, isNotNull, reason: '${e.key} 单一音标');
      expect(examplesFor(entry.word), isNotEmpty, reason: '${e.key} 例句');
      log('lookup "${e.key}" -> ${entry.word} viaLemma=$viaLemma '
          'sense=${entry.briefSense} ipa=/${entry.phonetic}/ tag=none');
    }
    // 近拼误推回归：online 不推 outline 等（直查已命中，不走 similar）。
    expect(dict.lookup('online').$1!.word, isNot('outline'));
    expect(dict.lookup('internet').$1!.word, isNot('interest'));
    expect(dict.lookup('app').$1!.word, isNot('apt'));
    expect(dict.lookup('VPN').$1!.word, isNot('van'));
    log('no near-spelling fallback: online/internet/app/VPN exact');

    final phrases = <String, String>{
      'log in': '登录',
      'sign in': '登录',
      'sign up': '注册',
      'log out': '退出登录',
      'search engine': '搜索引擎',
      'text message': '短信',
      'email address': '电子邮箱地址',
      'social media': '社交媒体',
      'QR code': '二维码',
      'qr code': '二维码',
      'qr-code': '二维码',
      'log-in': '登录',
    };
    for (final e in phrases.entries) {
      final entry = dict.lookupPhrase(e.key);
      expect(entry, isNotNull, reason: '${e.key} 短语直达');
      expect(entry!.translation, contains(e.value));
      expect(entry.tag, isNull);
      expect(examplesFor(entry.word), isNotEmpty, reason: '${e.key} 例句');
      log('phrase "${e.key}" -> ${entry.word} sense=${entry.briefSense}');
    }
    // 义项区分：sign in 首义登录、签到次义；sign up 首义注册、报名次义；
    // laptop 不误给「本本」。
    final signIn = dict.lookupPhrase('sign in')!;
    expect(signIn.translation.indexOf('登录'),
        lessThan(signIn.translation.indexOf('签到')));
    final signUp = dict.lookupPhrase('sign up')!;
    expect(signUp.translation.indexOf('注册'),
        lessThan(signUp.translation.indexOf('报名')));
    expect(dict.lookup('laptop').$1!.translation, isNot(contains('本本')));
    log('sense order: sign in 登录<签到, sign up 注册<报名, laptop=笔记本电脑');

    // 联想：前缀与别名/缩写都能看到目标条目。
    for (final (prefix, word) in [
      ('onl', 'online'),
      ('inter', 'internet'),
      ('e-ma', 'email'),
      ('globalis', 'globalization'),
      ('vp', 'VPN'),
      ('ur', 'URL'),
      ('qr', 'QR code'),
      ('log i', 'log in'),
    ]) {
      final words = dict.suggest(prefix).map((e) => e.word).toList();
      expect(words, contains(word), reason: 'suggest $prefix 含 $word');
      log('suggest "$prefix" -> ${words.take(4).join(",")}');
    }
    // 音源：新词无真人录音（退 TTS 标类型，不冒充）。
    for (final w in ['online', 'internet', 'app', 'VPN', 'AI', 'QR code']) {
      expect(humanClipFor(w, uk: true), isNull);
      expect(humanClipFor(w, uk: false), isNull);
    }
    log('human audio for new entries: none (TTS fallback, labelled)');
    log('dict entries=${dict.entries.length}');
  });

  testWidgets('A 首页 online 联想首行准确义 + 回车进详情', (tester) async {
    setView(tester);
    await tester.pumpWidget(await app(const HomePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    tester.testTextInput.enterText('online');
    await tester.pump();
    expect(find.text('online'), findsWidgets);
    expect(find.textContaining('在线'), findsWidgets);
    expect(find.text('outline'), findsNothing);
    log('home typing "online": suggestion online/在线, no outline');
    // 物理回车（硬件键）直接提交。
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsOneWidget);
    expect(find.textContaining('在线的'), findsWidgets);
    log('home physical Enter "online" -> DetailPage PASS');
  });

  testWidgets('B 首页未命中常驻横幅，改输入即清', (tester) async {
    setView(tester);
    await tester.pumpWidget(await app(const HomePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    tester.testTextInput.enterText('zzqqx');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.textContaining('离线词库未收录「zzqqx」'), findsOneWidget);
    expect(find.byType(DetailPage), findsNothing);
    log('home submit "zzqqx" -> persistent not-found banner, no detail');
    tester.testTextInput.enterText('zzqq');
    await tester.pump();
    expect(find.textContaining('离线词库未收录'), findsNothing);
    log('edit input -> banner cleared (not stale)');
  });

  testWidgets('B 详情顶部未命中落未收录页，旧义不冒充', (tester) async {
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
    expect(find.byType(NotFoundPage), findsOneWidget);
    expect(find.textContaining('离线词库未收录「zzqqx」'), findsOneWidget);
    expect(find.textContaining('这不是上一词条的结果'), findsOneWidget);
    log('detail top "zzqqx" -> NotFoundPage, old who senses not shown as result');
  });

  testWidgets('A 详情顶部 log in / vpn 直达，大小写一致', (tester) async {
    setView(tester);
    final who = dict.lookup('who').$1!;
    await tester.pumpWidget(await app(DetailPage(entry: who)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    tester.testTextInput.enterText('log in');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsOneWidget);
    expect(find.text('log in'), findsWidgets);
    expect(find.textContaining('登录'), findsWidgets);
    log('detail top "log in" -> DetailPage 登录 PASS');
    // 再查小写 vpn 落 VPN 条，无「查询词形」多余提示。
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    tester.testTextInput.enterText('vpn');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('VPN'), findsWidgets);
    expect(find.textContaining('虚拟专用网络'), findsWidgets);
    expect(find.textContaining('查询词形'), findsNothing);
    log('detail top "vpn" -> VPN 虚拟专用网络, no form note PASS');
  });

  testWidgets('B 首页短语 Enter 直达 + Shift+Enter 换行 + 组词不提交',
      (tester) async {
    setView(tester);
    await tester.pumpWidget(await app(const HomePage()));
    await tester.pumpAndSettle();
    final field = find.byType(TextField).first;
    await tester.tap(field);
    await tester.pump();
    final state = tester.state<EditableTextState>(
      find.byType(EditableText).first,
    );
    // 组词中按回车不提交。
    state.widget.controller.value = const TextEditingValue(
      text: 'pingguo',
      selection: TextSelection.collapsed(offset: 7),
      composing: TextRange(start: 0, end: 7),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.byType(DetailPage), findsNothing);
    log('composing + Enter: not submitted (IME confirm first)');
    // Shift+Enter 换行不提交。
    tester.testTextInput.enterText('log in');
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(find.byType(DetailPage), findsNothing);
    expect(state.widget.controller.text, contains('\n'));
    log('Shift+Enter: newline kept, not submitted');
    // 普通回车提交短语直达详情。
    tester.testTextInput.enterText('log in');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsOneWidget);
    expect(find.textContaining('登录'), findsWidgets);
    log('home physical Enter "log in" -> DetailPage PASS');
  });

  testWidgets('B 360dp 字号1.3 首页按钮不截短', (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 780 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 780),
          textScaler: TextScaler.linear(1.3),
        ),
        child: await app(const HomePage(), brightness: Brightness.light),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final label in ['查词历史', '背单词']) {
      final finder = find.text(label);
      if (finder.evaluate().isNotEmpty) {
        final text = tester.widget<Text>(finder.first);
        expect(text.maxLines, 2, reason: '$label 允许两行');
        log('360dp/1.3 quick action "$label" maxLines=2 present');
      }
    }
    log('360dp textScaler=1.3 home renders without exception');
  });
}
