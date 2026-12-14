import 'dart:convert';

import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/storage.dart';
import 'package:clean_dictionary/design_tokens.dart';
import 'package:clean_dictionary/models/word_entry.dart';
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

/// 0.12.1：AI 服务与每日一词下线、简洁首页、旧配置迁移。
const _entries = [
  WordEntry(word: 'abandon', translation: 'vt. 放弃', phonetic: 'əˈbændən'),
  WordEntry(word: 'ability', translation: 'n. 能力', phonetic: 'əˈbɪləti'),
];

Future<Widget> _app(Widget home) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('lexisle/platform'),
        (call) async => null,
      );
  SharedPreferences.setMockInitialValues({
    'history': jsonEncode(['abandon', 'ability']),
    'favorites': jsonEncode(['abandon']),
  });
  final storage = await Storage.open();
  final config = AppearanceConfig.defaults;
  const palette = Palette.oled;
  return ProviderScope(
    overrides: [
      dictionaryProvider.overrideWith(
        (ref) async => Dictionary.fromEntries(_entries),
      ),
      storageProvider.overrideWith((ref) async => storage),
    ],
    child: MaterialApp(
      theme: appTheme(Brightness.dark, config: config, palette: palette),
      builder: (context, child) {
        final size = MediaQuery.sizeOf(context);
        return prism.Theme(
          data: prismTheme(Brightness.dark, palette: palette),
          child: DefaultTextStyle(
            style: const TextStyle(
              color: Colors.white,
              decoration: TextDecoration.none,
            ),
            child: prism.ViewScope(
              size: size,
              isMobile: true,
              child: prism.LiquidGlassScope(
                enabled: true,
                quality: prism.LiquidGlassQuality.standard,
                child: prism.LiquidGlassHost(enabled: true, child: child!),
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
  test('旧配置迁移：每日一词/AI 快捷丢弃、模块隐藏、快捷最多四个', () {
    final layout = const HomeLayoutConfig(
      modules: [
        HomeModuleConfig(id: HomeModuleId.dailyWord),
        HomeModuleConfig(id: HomeModuleId.quickActions),
        HomeModuleConfig(id: HomeModuleId.recent),
        HomeModuleConfig(id: HomeModuleId.progress),
      ],
      quickActions: [
        QuickActionIds.dailyWord,
        QuickActionIds.aiChat,
        QuickActionIds.translate,
        QuickActionIds.randomWord,
        QuickActionIds.learn,
        QuickActionIds.favorites,
        QuickActionIds.history,
      ],
    ).sanitized();
    expect(layout.isVisible(HomeModuleId.dailyWord), isFalse);
    expect(layout.isVisible(HomeModuleId.progress), isFalse);
    expect(layout.quickActions, [
      QuickActionIds.translate,
      QuickActionIds.randomWord,
      QuickActionIds.learn,
      QuickActionIds.favorites,
    ]);
    // 随机一词保留。
    expect(QuickActionIds.all, contains(QuickActionIds.randomWord));
    expect(QuickActionIds.all, isNot(contains(QuickActionIds.dailyWord)));
  });

  test('旧 AI 配置键启动清理，用户数据保留', () async {
    SharedPreferences.setMockInitialValues({
      'ai_byok_base_url': 'https://example.com',
      'ai_byok_model': 'm',
      'ai_configs': '[]',
      'favorites': jsonEncode(['abandon']),
    });
    final storage = await Storage.open();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('ai_byok_base_url'), isFalse);
    expect(prefs.containsKey('ai_byok_model'), isFalse);
    expect(prefs.containsKey('ai_configs'), isFalse);
    expect(storage.favorites, ['abandon']);
  });

  testWidgets('极简首页：问候+输入+折叠最近，无 AI/每日一词/功能格子', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await _app(const HomePage()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('greeting-header')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-search-field')), findsOneWidget);
    // 快捷入口默认隐藏（外观实验室/布局编辑可调回），功能格子全删。
    for (final label in ['随机一词', '词汇学习']) {
      expect(find.text(label), findsNothing, reason: label);
    }
    expect(find.text('每日一词'), findsNothing);
    expect(find.text('AI'), findsNothing);
    expect(find.textContaining('AI 服务'), findsNothing);
    expect(find.text('学习进度'), findsNothing);
    // 最近查询默认显示最近三条，词行直接出现，全部入口在。
    expect(find.text('最近查询'), findsOneWidget);
    expect(find.text('abandon'), findsOneWidget);
    expect(find.byKey(const ValueKey('recent-all')), findsOneWidget);
  });

  testWidgets('设置页无 AI 服务入口', (tester) async {
    await tester.pumpWidget(await _app(const SettingsPage()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('AI 服务'), findsNothing);
    expect(find.textContaining('BYOK'), findsNothing);
  });
}
