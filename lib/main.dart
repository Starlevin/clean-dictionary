import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'app_name.dart';
import 'design_tokens.dart';
import 'pages/home_page.dart';
import 'providers/providers.dart';
import 'theme.dart';
import 'widgets/glass.dart';

void main() {
  runApp(const ProviderScope(child: CleanDictionaryApp()));
}

class CleanDictionaryApp extends ConsumerWidget {
  const CleanDictionaryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quality =
        ref.watch(glassQualityProvider).value ?? GlassQuality.standard;
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        // prism_ui 液态玻璃宿主：LiquidGlassHost 负责背景捕获，
        // LiquidGlassScope 下发开关与质量分级；prism 主题与
        // design_tokens 同源。DefaultTextStyle 兜底防黄线回归。
        final brightness = Theme.of(context).brightness;
        final p = Palette.of(context);
        final size = MediaQuery.sizeOf(context);
        return prism.Theme(
          data: prismTheme(brightness),
          child: DefaultTextStyle(
            style: TextStyle(
              color: p.textPrimary,
              decoration: TextDecoration.none,
            ),
            child: prism.ViewScope(
              size: size,
              isMobile: size.width < 600,
              child: prism.LiquidGlassScope(
                enabled: quality != GlassQuality.off,
                quality: quality == GlassQuality.ultra
                    ? prism.LiquidGlassQuality.ultra
                    : prism.LiquidGlassQuality.standard,
                child: prism.LiquidGlassHost(
                  enabled: quality != GlassQuality.off,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
      },
      home: const HomePage(),
    );
  }
}
