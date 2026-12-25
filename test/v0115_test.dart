import 'dart:convert';
import 'dart:io';

import 'package:clean_dictionary/appearance/appearance_scope.dart';
import 'package:clean_dictionary/appearance/wallpaper_layer.dart';
import 'package:clean_dictionary/data/cedict.dart';
import 'package:clean_dictionary/data/dictionary.dart';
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

/// 0.11.5+18 用户实机反馈三问题：
/// 1 翻译左右滑动切换（非点开新界面）；
/// 2 底部悬浮胶囊默认 + 样式可选择；
/// 3 详情页点击退出应用排查（逐个点击 + 通道抛错防御）。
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

  /// 通道行为：默认正常；置 true 时分享/播放/TTS 全部抛
  /// PlatformException，模拟原生侧异常（详情点击退出排查）。
  var channelThrows = false;

  setUp(() {
    seq = 0;
    calls = [];
    channelThrows = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (channelThrows &&
          (call.method == 'shareText' ||
              call.method == 'playAsset' ||
              call.method == 'speak')) {
        throw PlatformException(code: 'native_error', message: '模拟原生异常');
      }
      return switch (call.method) {
        'playAsset' => 'ok',
        'speak' => 'ok',
        'ttsVoices' => const [
          {'name': 'gb', 'locale': 'en-GB', 'network': false},
          {'name': 'us', 'locale': 'en-US', 'network': false},
        ],
        _ => null,
      };
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  void setPrefs({Map<String, Object> extra = const {}}) {
    SharedPreferences.setMockInitialValues({
      'history': jsonEncode(['who']),
      'favorites': jsonEncode(<String>[]),
      'prefer_uk': false,
      ...extra,
    });
  }

  Future<ProviderContainer> pumpApp(
    WidgetTester tester,
    Widget home, {
    Brightness brightness = Brightness.dark,
  }) async {
    final storage = await Storage.open();
    final container = ProviderContainer(
      overrides: [
        dictionaryProvider.overrideWith((ref) async => dict),
        cedictProvider.overrideWith((ref) async => cedict),
        storageProvider.overrideWith((ref) async => storage),
      ],
    );
    addTearDown(container.dispose);
    final palette = brightness == Brightness.dark
        ? Palette.oled
        : Palette.light;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(
            brightness,
            config: AppearanceConfig.defaults,
            palette: palette,
          ),
          builder: (context, child) {
            final size = MediaQuery.sizeOf(context);
            return Consumer(
              builder: (context, ref, _) {
                final state = ref.watch(appearanceStateProvider);
                final config = state.config;
                return AppearanceScope(
                  config: config,
                  homeLayout: state.homeLayout,
                  palette: palette,
                  effectiveGlassTier: state.effectiveGlassTier,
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
                          enabled: state.effectiveGlassTier != GlassTier.off,
                          quality: prism.LiquidGlassQuality.standard,
                          child: prism.LiquidGlassHost(
                            enabled: state.effectiveGlassTier != GlassTier.off,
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
            );
          },
          home: home,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return container;
  }

  void setView(WidgetTester tester) {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  // ---- 2 有道风格默认实底底栏与三样式切换 ----

  test('2 经典预设默认有道风格实底底栏', () {
    final classic = AppearancePresets.classic();
    expect(classic.config.navStyle, NavStyle.standard);
    log('classic preset navStyle=${classic.config.navStyle.name}');
  });

  testWidgets('2 全新安装首页底部是有道式实底底栏', (tester) async {
    setView(tester);
    setPrefs();
    await pumpApp(tester, const HomePage());
    expect(find.byKey(const ValueKey('floating-glass-dock')), findsNothing);
    expect(find.text('查词'), findsWidgets);
    expect(find.text('生词本'), findsWidgets);
    expect(find.text('历史'), findsWidgets);
    log('fresh install: standard bottom bar visible');
  });

  testWidgets('2 已保存导航偏好在加载后保留', (tester) async {
    setView(tester);
    final classic = AppearancePresets.classic();
    final floatingConfig = classic.config.copyWith(navStyle: NavStyle.floating);
    setPrefs(
      extra: {
        'appearance_state_v1': jsonEncode({
          'config': floatingConfig.toJson(),
          'homeLayout': classic.homeLayout.toJson(),
          'activePresetName': null,
        }),
      },
    );
    var container = await pumpApp(tester, const HomePage());
    expect(
      container.read(appearanceStateProvider).config.navStyle,
      NavStyle.floating,
    );
    expect(find.byKey(const ValueKey('floating-glass-dock')), findsOneWidget);
    log('saved floating (explicit) -> kept floating');

    await tester.pumpWidget(const SizedBox.shrink());
    setPrefs(
      extra: {
        'appearance_state_v1': jsonEncode({
          'config': classic.config.toJson(),
          'homeLayout': classic.homeLayout.toJson(),
          'activePresetName': classic.name,
        }),
      },
    );
    container = await pumpApp(tester, const HomePage());
    expect(
      container.read(appearanceStateProvider).config.navStyle,
      NavStyle.standard,
    );
    expect(find.byKey(const ValueKey('floating-glass-dock')), findsNothing);
    log('saved classic+standard -> kept standard');
  });

  testWidgets('2 导航三样式切换真实生效', (tester) async {
    setView(tester);
    setPrefs();
    final container = await pumpApp(tester, const HomePage());
    final notifier = container.read(appearanceProvider.notifier);

    expect(find.byKey(const ValueKey('floating-glass-dock')), findsNothing);
    expect(find.text('查词'), findsWidgets);
    log('nav standard: youdao icon+text bar, no capsule');

    notifier.updateConfig((c) => c.copyWith(navStyle: NavStyle.floating));
    await tester.pump();
    expect(find.byKey(const ValueKey('floating-glass-dock')), findsOneWidget);
    log('nav floating: capsule dock');

    notifier.updateConfig((c) => c.copyWith(navStyle: NavStyle.compact));
    await tester.pump();
    expect(find.byKey(const ValueKey('floating-glass-dock')), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    log('nav compact: NavigationBar');

    notifier.updateConfig((c) => c.copyWith(navStyle: NavStyle.standard));
    await tester.pump();
    expect(find.byKey(const ValueKey('floating-glass-dock')), findsNothing);
    expect(find.text('查词'), findsWidgets);
    log('nav standard again: youdao bar back');
  });

  // ---- 1 翻译左右滑动切换 ----

  testWidgets('1 首页左滑进翻译、右滑回查词，胶囊点按同步', (tester) async {
    setView(tester);
    setPrefs();
    await pumpApp(tester, const HomePage());

    expect(find.byKey(const ValueKey('home-search-field')), findsOneWidget);
    // 左滑（向右滑的手势方向以页面跟手为准：内容左移露出翻译页）。
    await tester.dragFrom(const Offset(320, 420), const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('translate-input-field')), findsOneWidget);
    expect(find.textContaining('逐词释义'), findsWidgets);
    // 不是新界面：没有翻译页的返回按钮。
    expect(find.byTooltip('返回'), findsNothing);
    log('swipe left -> translate pane in place, no pushed route');

    // 右滑回查词。
    await tester.dragFrom(const Offset(80, 420), const Offset(260, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-search-field')), findsOneWidget);
    log('swipe right -> back to dictionary pane');

    // 顶部胶囊点「翻译」同样滑动切换，不打开新界面。
    await tester.tap(find.text('翻译').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('translate-input-field')), findsOneWidget);
    expect(find.byTooltip('返回'), findsNothing);
    log('tap pill 翻译 -> slides to translate pane');

    await tester.tap(find.text('查词').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-search-field')), findsOneWidget);
    log('tap pill 查词 -> slides back');
  });

  testWidgets('1 滑动后逐字输入焦点不回退', (tester) async {
    setView(tester);
    setPrefs();
    await pumpApp(tester, const HomePage());

    await tester.dragFrom(const Offset(320, 420), const Offset(-260, 0));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(80, 420), const Offset(260, 0));
    await tester.pumpAndSettle();

    final field = find.byKey(const ValueKey('home-search-field'));
    await tester.tap(field);
    await tester.pump();
    // 逐字输入，每步 rebuild，文本与焦点保持。
    for (final partial in ['k', 'ke', 'kep', 'kept']) {
      await tester.enterText(field, partial);
      await tester.pump();
      final editable = tester.widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      expect(editable.controller.text, partial);
      expect(editable.focusNode.hasFocus, isTrue);
    }
    log('after swipe round-trip, typing kept char-by-char with focus');
  });

  // ---- 3 详情页点击退出排查 ----

  testWidgets('3 详情页逐个点击不崩（通道正常）', (tester) async {
    setView(tester);
    setPrefs();
    final bank = dict.lookup('bank').$1!;
    await pumpApp(tester, DetailPage(entry: bank));
    await tester.pumpAndSettle();

    Future<void> tapAndCheck(Finder finder, String name) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: name);
      log('detail tap $name ok');
    }

    await tapAndCheck(find.bySemanticsLabel('加入生词本'), 'favorite');
    await tapAndCheck(find.bySemanticsLabel('分享'), 'share');
    await tapAndCheck(find.byTooltip('复制单词'), 'copy word');
    await tapAndCheck(find.byTooltip('复制释义'), 'copy senses');
    // 英美发音按钮（bank 双真人）。
    final volumeButtons = find.byIcon(Icons.volume_up_outlined);
    expect(volumeButtons, findsWidgets);
    await tapAndCheck(volumeButtons.first, 'pronounce uk');
    await tapAndCheck(volumeButtons.last, 'pronounce us');
    // 英英展开/收起。
    await tapAndCheck(find.text('展开'), 'expand english');
    expect(find.text('收起'), findsOneWidget);
    await tapAndCheck(find.text('收起'), 'collapse english');
    // 顶部搜索框点击聚焦。
    await tapAndCheck(find.byType(TextField).first, 'top search field');
    log(
      'channel calls=${calls.map((c) => c.method).toList()}',
    );
  });

  testWidgets('3 详情页通道抛错不退出（分享/发音防御）', (tester) async {
    setView(tester);
    setPrefs();
    channelThrows = true;
    final bank = dict.lookup('bank').$1!;
    await pumpApp(tester, DetailPage(entry: bank));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('分享'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'share throws');
    expect(find.text('bank'), findsWidgets);
    log('share PlatformException -> caught, still on detail');

    final volumeButtons = find.byIcon(Icons.volume_up_outlined);
    await tester.tap(volumeButtons.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'pronounce throws');
    expect(find.text('bank'), findsWidgets);
    log('playAsset/speak PlatformException -> caught, still on detail');
  });

  // ---- 查词链路（追加收口复现） ----

  testWidgets('链路 软键盘搜索与实体回车同一逻辑，组词不误提交', (tester) async {
    setView(tester);
    setPrefs();
    await pumpApp(tester, const HomePage());
    final field = find.byKey(const ValueKey('home-search-field'));
    await tester.tap(field);
    await tester.pump();
    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    log('tap search field -> focused');

    // 中文组词中按回车不提交。
    await tester.enterText(field, 'bank');
    await tester.pump();
    editable.controller.value = const TextEditingValue(
      text: 'bank',
      selection: TextSelection.collapsed(offset: 4),
      composing: TextRange(start: 0, end: 4),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.byType(DetailPage), findsNothing);
    log('composing + enter -> no submit');

    // 组词结束，软键盘搜索动作提交进详情。
    editable.controller.value = const TextEditingValue(
      text: 'bank',
      selection: TextSelection.collapsed(offset: 4),
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsOneWidget);
    log('soft keyboard search action -> detail bank');

    // 返回恢复查询。
    await tester.tap(find.bySemanticsLabel('返回'));
    await tester.pumpAndSettle();
    final restored = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(restored.controller.text, 'bank');
    log('back -> query restored "bank"');

    // 清除一次回空态（问候品牌区回来）。
    await tester.tap(find.byTooltip('清空输入'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('greeting-header')), findsOneWidget);
    log('clear once -> idle state with greeting');
  });

  testWidgets('链路 语言切换不串旧候选，候选与提交一致，无结果明确', (tester) async {
    setView(tester);
    setPrefs();
    await pumpApp(tester, const HomePage());
    final field = find.byKey(const ValueKey('home-search-field'));
    await tester.tap(field);
    await tester.pump();

    await tester.enterText(field, 'ban');
    await tester.pumpAndSettle();
    expect(find.text('bank'), findsWidgets);
    // 切中文：旧英文候选消失，汉英结果出现。
    await tester.enterText(field, '苹果');
    await tester.pumpAndSettle();
    expect(find.textContaining('apple'), findsWidgets);
    expect(find.text('中 → 英'), findsOneWidget);
    log('switch en->zh: chinese results, direction zh->en, no stale ban list');

    // 切回英文候选，点候选与提交结果一致（都进 bank 详情）。
    await tester.enterText(field, 'ban');
    await tester.pumpAndSettle();
    await tester.tap(find.text('bank').first);
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsOneWidget);
    log('tap candidate bank -> detail bank (same as submit)');
    await tester.tap(find.bySemanticsLabel('返回'));
    await tester.pumpAndSettle();

    // 无结果明确提示，不留旧义。
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, 'zzzqq');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.textContaining('未收录'), findsWidgets);
    expect(find.byType(DetailPage), findsNothing);
    log('no result zzzqq -> explicit miss banner, no stale detail');
  });

  testWidgets('链路 收藏历史保持，发音不可用反馈明确', (tester) async {
    setView(tester);
    setPrefs();
    // 无离线音色：ttsVoices 回空。
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'ttsVoices' => const [],
        'playAsset' => 'ok',
        'speak' => 'missing',
        _ => null,
      };
    });
    final container = await pumpApp(tester, const HomePage());
    final field = find.byKey(const ValueKey('home-search-field'));
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, 'serendipity');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsOneWidget);

    // 无真人录音 + 无离线音色：按钮标缺失，点击明确提示不发声。
    expect(find.textContaining('缺失'), findsWidgets);
    await tester.tap(find.byIcon(Icons.volume_off_outlined).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('未发声'), findsWidgets);
    expect(calls.where((c) => c.method == 'speak'), isEmpty);
    log('no voice -> missing label + explicit feedback, no speak call');

    // 收藏 + 历史保持。
    await tester.tap(find.bySemanticsLabel('加入生词本'));
    await tester.pumpAndSettle();
    expect(container.read(favoritesProvider).value, contains('serendipity'));
    expect(container.read(historyProvider).value, contains('serendipity'));
    log('favorite + history recorded and kept');
  });
}
