import 'dart:convert';
import 'dart:io';

import 'package:clean_dictionary/data/cedict.dart';
import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/storage.dart';
import 'package:clean_dictionary/design_tokens.dart';
import 'package:clean_dictionary/pages/home_page.dart';
import 'package:clean_dictionary/providers/providers.dart';
import 'package:clean_dictionary/theme.dart';
import 'package:clean_dictionary/widgets/glass.dart';
import 'package:clean_dictionary/widgets/word_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:shared_preferences/shared_preferences.dart';

/// 0.8.0+10 纯黑淡蓝定稿回归：A 视觉交互 + B 数据入口。
void main() {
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

  group('A 纯黑淡蓝色板与默认主题', () {
    test('OLED 纯黑 #000 / 卡面中性 #111 / 暖白字 / 冰蓝点亮', () {
      expect(Palette.oled.background, const Color(0xFF000000));
      expect(Palette.oled.surface, const Color(0xFF111111));
      expect(Palette.oled.brand, const Color(0xFFB9DFFF));
      // 中性灰阶：卡面/分割线 R=G=B，无蓝黑底。
      for (final c in [
        Palette.oled.surface,
        Palette.oled.surfaceAlt,
        Palette.oled.divider,
        Palette.dark.background,
        Palette.dark.surface,
      ]) {
        expect(c.r, c.g, reason: '$c 应为中性灰');
        expect(c.g, c.b, reason: '$c 应为中性灰');
      }
      // 暖白字：R>=G>=B 且非冷白。
      final t = Palette.oled.textPrimary;
      expect(t.r >= t.g && t.g >= t.b, isTrue);
      expect(Palette.dark.brand, const Color(0xFFB9DFFF));
    });

    test('纸白浅色 + 淡蓝品牌可读', () {
      expect(Palette.light.background, const Color(0xFFFAF8F3));
      expect(Palette.light.brand, const Color(0xFF38648F));
    });

    test('首次默认 OLED；显式偏好不被新默认覆盖', () {
      expect(AppearanceConfig.defaults.themeMode, AppThemeMode.oled);
      expect(
        AppearanceConfig.fromJson({'themeMode': 'light'}).themeMode,
        AppThemeMode.light,
      );
      expect(
        AppearanceConfig.fromJson({'themeMode': 'system'}).themeMode,
        AppThemeMode.system,
      );
      expect(
        AppearanceConfig.fromJson({'darkMode': false}).themeMode,
        AppThemeMode.light,
      );
      // 无 themeMode 字段（未显式选过）才落到新默认。
      expect(
        AppearanceConfig.fromJson({'glassTier': 'off'}).themeMode,
        AppThemeMode.oled,
      );
    });

    test('已保存外观的显式主题在 Provider 加载后保留', () async {
      SharedPreferences.setMockInitialValues({
        'appearance_state_v1': jsonEncode({
          'config': const AppearanceConfig(
            themeMode: AppThemeMode.light,
          ).toJson(),
          'homeLayout': HomeLayoutConfig.defaults.toJson(),
          'activePresetName': null,
        }),
      });
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final state = await c.read(appearanceProvider.future);
      expect(state.config.themeMode, AppThemeMode.light);
    });

    test('全新安装（无保存外观）默认 OLED', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final state = await c.read(appearanceProvider.future);
      expect(state.config.themeMode, AppThemeMode.oled);
    });
  });

  group('B 数据修正与补条', () {
    test('错误词形 feets/mader/gones/bthe 全库排除', () {
      const bad = {'feets', 'mader', 'gones', 'bthe', 'childrens'};
      for (final e in dict.entries) {
        expect(bad.contains(e.word), isFalse, reason: e.word);
        for (final (_, form) in e.exchangeForms) {
          expect(bad.contains(form), isFalse, reason: '${e.word} -> $form');
        }
        expect(e.exchange ?? '', isNot(contains(':feets')));
        expect(e.exchange ?? '', isNot(contains(':mader')));
        expect(e.exchange ?? '', isNot(contains(':gones')));
        expect(e.exchange ?? '', isNot(contains(':bthe')));
      }
      for (final b in bad) {
        expect(dict.lookup(b).$1, isNull, reason: b);
      }
    });

    test('feet/made/gone/bathing 原形与真实义项', () {
      final feet = dict.lookup('feet').$1!;
      expect(feet.exchangeForms, contains(('原形', 'foot')));
      expect(feet.translation, contains('脚'));
      expect(dict.lookup('foot').$1!.translation, contains('英尺'));

      final made = dict.lookup('made').$1!;
      expect(made.exchangeForms, contains(('原形', 'make')));
      expect(made.translation, contains('make的过去式'));
      expect(dict.lookup('make').$1!.translation, contains('制造'));

      final gone = dict.lookup('gone').$1!;
      expect(gone.exchangeForms, contains(('原形', 'go')));
      expect(gone.translation, contains('go的过去分词'));
      expect(dict.lookup('go').$1!.translation, contains('去'));

      final bathing = dict.lookup('bathing').$1!;
      expect(bathing.exchangeForms, contains(('原形', 'bathe')));
      expect(dict.lookup('bathe').$1!.translation, contains('洗澡'));
      expect(dict.lookup('bath').$1!.translation, contains('浴室'));
    });

    test('音标西里尔 ә/є 规范化为 ə/ɛ（全库扫描）', () {
      for (final e in dict.entries) {
        final p = e.phonetic ?? '';
        expect(p.contains('ә'), isFalse, reason: '${e.word} $p');
        expect(p.contains('є'), isFalse, reason: '${e.word} $p');
        expect(p.contains('ε'), isFalse, reason: '${e.word} $p');
      }
      expect(dict.lookup('inspire').$1!.phonetic, contains('ə'));
      expect(dict.lookup('tomato').$1!.phonetic, contains('ə'));
      expect(dict.lookup('aerial').$1!.phonetic, contains('ɛ'));
    });

    test('日常短语补条真实中译 + 前缀联想', () {
      const expected = {
        'train station': '火车站',
        'railway station': '火车站',
        'subway station': '地铁站',
        'cell phone': '手机',
        'good morning': '早上好',
      };
      for (final e in expected.entries) {
        final hit = dict.lookupPhrase(e.key);
        expect(hit, isNotNull, reason: e.key);
        expect(hit!.translation, contains(e.value), reason: e.key);
        expect(hit.phonetic, isNotNull, reason: e.key);
      }
      expect(
        dict.suggest('train st').map((e) => e.word),
        contains('train station'),
      );
      expect(
        dict.suggest('railway').map((e) => e.word),
        contains('railway station'),
      );
      expect(
        dict.suggest('subway').map((e) => e.word),
        contains('subway station'),
      );
      expect(dict.suggest('cell p').map((e) => e.word), contains('cell phone'));
      expect(
        dict.suggest('good m').map((e) => e.word),
        contains('good morning'),
      );
      // 汉英侧手机/火车站与英汉补条互通。
      expect(cedict.search('手机').first.senses, contains('cell phone'));
      expect(cedict.search('火车站').first.senses, contains('train station'));
    });
  });

  group('A 界面回归（widget）', () {
    Future<Widget> app({bool classic = true}) async {
      final preset = AppearancePresets.classic();
      SharedPreferences.setMockInitialValues({
        'history': jsonEncode(['bank', 'abandon', 'give', 'child', 'read']),
        'favorites': jsonEncode(['tomato']),
        'prefer_uk': false,
        if (classic)
          'appearance_state_v1': jsonEncode({
            'config': preset.config.toJson(),
            'homeLayout': preset.homeLayout.toJson(),
            'activePresetName': preset.name,
          }),
      });
      final storage = await Storage.open();
      return ProviderScope(
        overrides: [
          dictionaryProvider.overrideWith((ref) async => dict),
          cedictProvider.overrideWith((ref) async => cedict),
          storageProvider.overrideWith((ref) async => storage),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.dark, palette: Palette.oled),
          builder: (context, child) {
            final size = MediaQuery.sizeOf(context);
            return prism.Theme(
              data: prismTheme(Brightness.dark, palette: Palette.oled),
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
          home: const HomePage(),
        ),
      );
    }

    void phone(WidgetTester tester) {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
    }

    testWidgets('无麦克风入口（本地识别未确认则隐藏）', (tester) async {
      phone(tester);
      await tester.pumpWidget(await app());
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.mic_none_outlined), findsNothing);
      expect(find.byIcon(Icons.mic), findsNothing);
      expect(find.byTooltip('语音输入'), findsNothing);
    });

    testWidgets('银行汉英方向自动识别为中→英，与结果一致', (tester) async {
      phone(tester);
      await tester.pumpWidget(await app());
      await tester.pumpAndSettle();
      expect(find.text('英 → 中'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '银行');
      await tester.pumpAndSettle();
      expect(find.text('中 → 英'), findsOneWidget);
      expect(find.text('英 → 中'), findsNothing);
      expect(find.textContaining('yín háng'), findsWidgets);
      // 切回英文输入方向随之恢复。
      await tester.enterText(find.byType(TextField).first, 'bank');
      await tester.pumpAndSettle();
      expect(find.text('英 → 中'), findsOneWidget);
    });

    testWidgets('列表滚到底最后一行完整露出在底栏上方', (tester) async {
      phone(tester);
      await tester.pumpWidget(await app());
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '银行');
      await tester.pumpAndSettle();
      final list = find.byType(ListView).first;
      // 拖到最底（多次上拖直到不再移动）。
      for (var i = 0; i < 12; i++) {
        await tester.drag(list, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      // 首页查词/翻译 PageView 是横向 Scrollable，取纵向列表的。
      final scrollable = tester.state<ScrollableState>(
        find.byWidgetPredicate(
          (w) =>
              w is Scrollable && w.axisDirection == AxisDirection.down,
        ).first,
      );
      expect(
        scrollable.position.pixels,
        scrollable.position.maxScrollExtent,
        reason: '应已滚到底',
      );
      // 最后一个可见行底边在底栏顶边之上（不被截住）。
      final barTop = tester.getTopLeft(find.text('生词本').last).dy - 20;
      final rows = find.byType(WordRow);
      if (rows.evaluate().isNotEmpty) {
        final lastBottom = tester.getBottomLeft(rows.last).dy;
        expect(lastBottom, lessThanOrEqualTo(barTop + 1));
      }
      final tiles = find.byType(ListTile);
      if (tiles.evaluate().isNotEmpty) {
        final lastBottom = tester.getBottomLeft(tiles.last).dy;
        expect(lastBottom, lessThanOrEqualTo(barTop + 1));
      }
    });

    testWidgets('键盘 inset 下候选列表不被遮（内容区收缩）', (tester) async {
      phone(tester);
      await tester.pumpWidget(await app());
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'aban');
      await tester.pumpAndSettle();
      // 模拟键盘占底部 320dp。
      tester.view.viewInsets = const FakeViewPadding(bottom: 320 * 2);
      addTearDown(() => tester.view.viewInsets = FakeViewPadding.zero);
      await tester.pumpAndSettle();
      final keyboardTop = 852 - 320;
      final firstRow = find.byType(WordRow).first;
      expect(firstRow, findsOneWidget);
      final rect = tester.getRect(firstRow);
      expect(rect.bottom, lessThanOrEqualTo(keyboardTop + 1));
      expect(rect.top, greaterThan(0));
      // 输入框仍在键盘上方可见。
      final fieldRect = tester.getRect(find.byType(TextField).first);
      expect(fieldRect.bottom, lessThanOrEqualTo(keyboardTop + 1));
    });
  });
}
