import 'dart:convert';

import 'package:clean_dictionary/ai/ai_models.dart';
import 'package:clean_dictionary/ai/prompt_io.dart';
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

/// 第四阶段 B：提示词变量/导入导出、模块化首页、导航样式、外观实验室冒烟。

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
      onlineEntryProvider.overrideWith((ref, word) async => null),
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
  group('提示词变量', () {
    test('word/sentence/language/level 渲染替换', () {
      const p = PromptTemplate(
        id: 'x',
        title: 't',
        template: '用{language}以{level}难度讲解 {word}，原句：{sentence}',
      );
      expect(
        p.render('abandon the plan'),
        '用中文以通用难度讲解 abandon，原句：abandon the plan',
      );
      expect(
        p.render('hello', language: 'English', level: '考研'),
        '用English以考研难度讲解 hello，原句：hello',
      );
      expect(p.needsInput, isTrue);
      expect(p.usedVariables, {'word', 'sentence', 'language', 'level'});
    });

    test('无占位符附输入；只有 language 不需要输入', () {
      const a = PromptTemplate(id: 'a', title: 't', template: '讲解');
      expect(a.render('word'), '讲解\n\nword');
      const b = PromptTemplate(id: 'b', title: 't', template: '用{language}回答');
      expect(b.needsInput, isFalse);
      expect(b.render(''), '用中文回答');
    });
  });

  group('提示词导入导出', () {
    test('导出不含 id/configId，导入往返一致', () {
      const prompts = [
        PromptTemplate(
          id: 'builtin-x',
          title: '深度查词',
          template: '讲解 {word}',
          builtIn: true,
          favorite: true,
          configId: 'cfg-1',
        ),
      ];
      final json = PromptIo.encode(prompts);
      expect(json.contains('cfg-1'), isFalse);
      expect(json.contains('builtin-x'), isFalse);
      final (imported, errors) = PromptIo.decode(json, idSeed: 1);
      expect(errors, isEmpty);
      expect(imported.single.title, '深度查词');
      expect(imported.single.favorite, isTrue);
      expect(imported.single.builtIn, isFalse);
      expect(imported.single.configId, isNull);
    });

    test('校验：非法 JSON / 缺字段跳过 / 裸数组可导入', () {
      expect(PromptIo.decode('not json').$1, isEmpty);
      expect(PromptIo.decode('{"type":"other","prompts":[]}').$2, isNotEmpty);
      final (imported, errors) = PromptIo.decode(
        jsonEncode([
          {'title': '好', 'template': '讲解 {input}'},
          {'title': '', 'template': 'x'},
          {'title': '缺内容'},
          'junk',
        ]),
        idSeed: 2,
      );
      expect(imported.length, 1);
      expect(errors.length, 3);
    });

    test('合并去重', () {
      const existing = [
        PromptTemplate(id: '1', title: 'A', template: '讲解 {word}'),
      ];
      const imported = [
        PromptTemplate(id: '2', title: 'A', template: '讲解 {word}'),
        PromptTemplate(id: '3', title: 'B', template: '翻译 {sentence}'),
      ];
      final (merged, added, skipped) = PromptIo.merge(existing, imported);
      expect(merged.length, 2);
      expect(added, 1);
      expect(skipped, 1);
    });
  });

  group('模块化首页与导航', () {
    testWidgets('paper 预设：每日一词在前、欢迎语替换、无提示词模块', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        await _app(const HomePage(), preset: AppearancePresets.paper()),
      );
      await tester.pumpAndSettle();
      expect(find.text('今日一词，慢慢读。'), findsOneWidget);
      expect(find.text('每日一词'), findsWidgets);
      expect(find.text('AI 快捷提示词'), findsNothing);
      // paper 是悬浮 Dock（navStyle 默认 floating）
      expect(find.byType(prism.NavigationDock), findsOneWidget);
    });

    testWidgets('classic 预设：实底导航栏、无欢迎语', (tester) async {
      tester.view.physicalSize = const Size(393 * 2, 852 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        await _app(const HomePage(), preset: AppearancePresets.classic()),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(prism.NavigationDock), findsNothing);
      expect(find.text('想查什么？'), findsNothing);
    });

    testWidgets('wallpaperGlass 预设：学习进度真实数据', (tester) async {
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
      // 进度模块在列表下方，滚动到可见
      for (var i = 0; i < 3; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -500));
        await tester.pumpAndSettle();
      }
      await tester.pumpAndSettle();
      expect(find.text('学习进度'), findsOneWidget);
      expect(find.text('生词本'), findsWidgets);
      expect(find.text('查词历史'), findsOneWidget);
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
