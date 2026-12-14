import 'dart:convert';

import 'package:clean_dictionary/app_name.dart';
import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/storage.dart';
import 'package:clean_dictionary/design_tokens.dart';
import 'package:clean_dictionary/models/word_entry.dart';
import 'package:clean_dictionary/pages/home_page.dart';
import 'package:clean_dictionary/pages/translate_page.dart';
import 'package:clean_dictionary/providers/providers.dart';
import 'package:clean_dictionary/theme.dart';
import 'package:clean_dictionary/widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:shared_preferences/shared_preferences.dart';

/// 0.12.3 简洁收口：查词放大镜+实时候选、翻译箭头提交，
/// 浅色阴影/描边清理（视觉由 golden 截图核对）。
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
    'history': jsonEncode(['abandon']),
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
  test('版本号 0.12.3', () {
    expect(kAppVersion, '0.12.3');
  });

  testWidgets('查词框是放大镜、无箭头；输入即出实时候选', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await _app(const HomePage()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('search-submit-button')), findsOneWidget);
    expect(find.byIcon(Icons.search), findsWidgets);
    // 箭头提交只在翻译面板（PageView 预建相邻页，查词页内无箭头
    // 需按可见性判断：翻译提交键存在但不在当前页）。
    final submitFinder = find.byKey(
      const ValueKey('translate-submit-button'),
    );
    if (submitFinder.evaluate().isNotEmpty) {
      final center = tester.getCenter(submitFinder);
      expect(center.dx, greaterThan(393), reason: '箭头应在右侧翻译页');
    }
    await tester.enterText(
      find.byKey(const ValueKey('home-search-field')),
      'aban',
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('abandon'), findsOneWidget);
  });

  testWidgets('翻译框箭头提交后才逐词对照', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      await _app(const Scaffold(body: TranslatePane())),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      find.byKey(const ValueKey('translate-submit-button')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('translate-input-field')),
      'abandon ability',
    );
    await tester.pump(const Duration(milliseconds: 600));
    // 未提交：不出结果。
    expect(find.textContaining('放弃'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('translate-submit-button')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('放弃'), findsOneWidget);
    expect(find.textContaining('能力'), findsOneWidget);
  });

  testWidgets('翻译带入文本视为已提交，直接出对照', (tester) async {
    await tester.pumpWidget(
      await _app(
        const Scaffold(body: TranslatePane(initialText: 'abandon')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('放弃'), findsOneWidget);
  });
}
