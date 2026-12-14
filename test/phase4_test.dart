import 'dart:convert';

import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/storage.dart';
import 'package:clean_dictionary/design_tokens.dart';
import 'package:clean_dictionary/models/word_entry.dart';
import 'package:clean_dictionary/pages/appearance_lab_page.dart';
import 'package:clean_dictionary/pages/home_page.dart';
import 'package:clean_dictionary/providers/providers.dart';
import 'package:clean_dictionary/theme.dart';
import 'package:clean_dictionary/widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:shared_preferences/shared_preferences.dart';

/// 第四阶段 B：模块化首页、导航样式、外观实验室冒烟（基础版无 AI）。

const _entries = [
  WordEntry(
    word: 'serendipity',
    translation: 'n. 偶然发现珍宝的运气',
    phonetic: 'ˌserənˈdɪpəti',
    tag: 'gre',
    frq: 18234,
  ),
  WordEntry(
    word: 'abandon',
    translation: 'vt. 放弃',
    phonetic: 'əˈbændən',
    tag: 'cet4',
    frq: 2182,
  ),
  WordEntry(
    word: 'ability',
    translation: 'n. 能力',
    phonetic: 'əˈbɪləti',
    tag: 'cet4',
    frq: 900,
  ),
];

Future<Widget> _app(
  Widget home, {
  ThemePackage? preset,
  Brightness brightness = Brightness.light,
}) async {
  SharedPreferences.setMockInitialValues({
    'history': jsonEncode(['abandon', 'ability']),
    'favorites': jsonEncode(['serendipity']),
    'prefer_uk': false,
    if (preset != null)
      'appearance_state_v1': jsonEncode({
        'config': preset.config.toJson(),
        'homeLayout': preset.homeLayout.toJson(),
        'activePresetName': preset.name,
      }),
  });
  final storage = await Storage.open();
  final dict = Dictionary.fromEntries(_entries);
  final config = preset?.config ?? AppearanceConfig.defaults;
  final seed = resolveSeedColor(config, brightness: brightness);
  final palette = seed == null
      ? (brightness == Brightness.dark ? Palette.dark : Palette.light)
      : Palette.fromSeed(Color(seed), brightness: brightness);
  return ProviderScope(
    overrides: [
      dictionaryProvider.overrideWith((ref) async => dict),
      storageProvider.overrideWith((ref) async => storage),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: appTheme(brightness, config: config, palette: palette),
      builder: (context, child) {
        final size = MediaQuery.sizeOf(context);
        return prism.Theme(
          data: prismTheme(brightness, palette: palette),
          child: DefaultTextStyle(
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
                  child: child ?? const SizedBox.shrink(),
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

void main() {
  group('模块化首页与导航', () {
    testWidgets('paper 预设：简洁首页、无每日一词/提示词模块', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        await _app(const HomePage(), preset: AppearancePresets.paper()),
      );
      await tester.pumpAndSettle();
      expect(find.text('每日一词'), findsNothing);
      expect(find.text('AI 快捷提示词'), findsNothing);
      // paper 是悬浮 Dock（navStyle 默认 floating）
      expect(find.byKey(const ValueKey('floating-glass-dock')), findsOneWidget);
    });

    testWidgets('classic 预设：悬浮胶囊导航、问候融入首页', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        await _app(const HomePage(), preset: AppearancePresets.classic()),
      );
      await tester.pumpAndSettle();
      // 经典预设底部默认悬浮胶囊（0.11.5 用户反馈），
      // 实底文字 tab 在外观实验室可选择。
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byKey(const ValueKey('floating-glass-dock')), findsOneWidget);
      expect(find.text('查词'), findsWidgets);
      expect(find.byKey(const ValueKey('greeting-header')), findsOneWidget);
    });

    testWidgets('wallpaperGlass 预设：简洁首页无学习进度卡', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        await _app(
          const HomePage(),
          preset: AppearancePresets.wallpaperGlass(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('学习进度'), findsNothing);
      expect(find.text('每日一词'), findsNothing);
      expect(find.text('生词本'), findsWidgets);
    });

    testWidgets('外观实验室渲染：预览 + 预设 + 分组', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(await _app(const AppearanceLabPage()));
      await tester.pumpAndSettle();
      expect(find.text('外观与个性化'), findsOneWidget);
      expect(find.text('serendipity'), findsOneWidget);
      expect(find.text('预设'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('液态玻璃'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('液态玻璃'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('主题分享'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('导出当前主题（JSON）'), findsOneWidget);
    });
  });
}
