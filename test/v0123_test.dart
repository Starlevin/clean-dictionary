import 'dart:convert';

import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/greeting.dart';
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
  WordEntry(word: 'apple', translation: 'n. 苹果', phonetic: 'ˈæpl'),
  WordEntry(word: 'bank', translation: 'n. 银行', phonetic: 'bæŋk'),
];

Future<Widget> _app(Widget home) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('lexisle/platform'),
        (call) async => null,
      );
  SharedPreferences.setMockInitialValues({
    'history': jsonEncode(['abandon', 'ability', 'apple', 'bank']),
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
  test('问候短句不孤行：全部变体不超过 12 字', () {
    final seen = <String>{};
    for (var day = 0; day < 370; day++) {
      for (final hour in [1, 6, 12, 15, 20]) {
        seen.add(localGreeting(DateTime(2026, 1, 1 + day, hour)));
      }
    }
    expect(seen.length, greaterThan(8));
    for (final line in seen) {
      expect(line.length, lessThanOrEqualTo(12), reason: line);
    }
  });

  testWidgets('最近查询默认三条 52dp + 全部入口，加号标注附件', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await _app(const HomePage()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('最近查询'), findsOneWidget);
    expect(find.text('abandon'), findsOneWidget);
    expect(find.text('ability'), findsOneWidget);
    expect(find.text('apple'), findsOneWidget);
    expect(find.text('bank'), findsNothing);
    expect(find.byKey(const ValueKey('recent-all')), findsOneWidget);
    final row = tester.getSize(find.byKey(const ValueKey('recent-abandon')));
    expect(row.height, inInclusiveRange(48, 56));
    expect(find.text('附件'), findsOneWidget);
  });

  testWidgets('翻译方向可交换，逐词释义标题，单词可点进词条', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await _app(const Scaffold(body: TranslatePane())));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('英语'), findsOneWidget);
    expect(find.text('简体中文'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('translate-input-field')),
      'abandon apple',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('translate-submit-button')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('逐词释义'), findsOneWidget);
    expect(find.textContaining('非整句翻译'), findsOneWidget);
    await tester.tap(find.text('abandon'));
    await tester.pumpAndSettle();
    expect(find.textContaining('放弃'), findsWidgets);
    // 返回后交换方向：标签互换、提示变中文。
        await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('translate-swap-direction')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('输入中文词语'), findsOneWidget);
  });
}
