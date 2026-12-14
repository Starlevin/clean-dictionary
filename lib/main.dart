import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'app_name.dart';
import 'appearance/appearance_scope.dart';
import 'appearance/wallpaper_layer.dart';
import 'design_tokens.dart';
import 'pages/home_page.dart';
import 'providers/providers.dart';
import 'theme.dart';
import 'widgets/glass.dart';

void main() {
  // 全局异常兜底：框架/异步未捕获错误只记录不退出应用
  // （用户实机反馈详情点击直接退出；具体路径已逐项防御，
  // 这里是最后一道，不掩盖功能失败提示）。
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  ui.PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Lexisle uncaught: $error');
    return true;
  };
  runApp(const ProviderScope(child: CleanDictionaryApp()));
}

class CleanDictionaryApp extends ConsumerStatefulWidget {
  const CleanDictionaryApp({super.key});

  @override
  ConsumerState<CleanDictionaryApp> createState() => _CleanDictionaryAppState();
}

class _CleanDictionaryAppState extends ConsumerState<CleanDictionaryApp> {
  // 自动降级帧监控：滚动窗口内慢帧过多时会话内降一档玻璃。
  int _framesInWindow = 0;
  int _slowFramesInWindow = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(_onFrameTimings);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_onFrameTimings);
    super.dispose();
  }

  void _onFrameTimings(List<ui.FrameTiming> timings) {
    final appearance = ref.read(appearanceStateProvider);
    if (!appearance.config.autoDowngrade ||
        appearance.effectiveGlassTier == GlassTier.off) {
      return;
    }
    for (final timing in timings) {
      _framesInWindow++;
      if (timing.totalSpan > const Duration(milliseconds: 34)) {
        _slowFramesInWindow++;
      }
    }
    if (_framesInWindow >= 240) {
      // 约 4 秒窗口内超过 1/4 帧慢于 34ms，判定设备吃力。
      if (_slowFramesInWindow > 60) {
        ref.read(appearanceProvider.notifier).sessionDowngrade();
      }
      _framesInWindow = 0;
      _slowFramesInWindow = 0;
    }
  }

  Palette _paletteFor(
    AppearanceConfig config, {
    required Brightness brightness,
    required int? dynamicSeed,
    bool oled = false,
  }) {
    final seed = resolveSeedColor(
      config,
      brightness: brightness,
      dynamicSeed: dynamicSeed,
    );
    if (seed == null) {
      if (oled) return Palette.oled;
      return brightness == Brightness.dark ? Palette.dark : Palette.light;
    }
    return Palette.fromSeed(Color(seed), brightness: brightness, oled: oled);
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceStateProvider);
    final config = appearance.config;
    final dynamicSeed = ref.watch(dynamicSeedProvider).value;
    final systemReduceMotion = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    final reduceMotionActive = switch (config.reduceMotion) {
      ReduceMotion.on => true,
      ReduceMotion.off => false,
      ReduceMotion.system => systemReduceMotion,
    };

    final lightPalette = _paletteFor(
      config,
      brightness: Brightness.light,
      dynamicSeed: dynamicSeed,
    );
    final darkPalette = _paletteFor(
      config,
      brightness: Brightness.dark,
      dynamicSeed: dynamicSeed,
      oled: config.themeMode == AppThemeMode.oled,
    );

    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: appTheme(
        Brightness.light,
        config: config,
        palette: lightPalette,
        reduceMotion: reduceMotionActive,
      ),
      darkTheme: appTheme(
        Brightness.dark,
        config: config,
        palette: darkPalette,
        oled: config.themeMode == AppThemeMode.oled,
        reduceMotion: reduceMotionActive,
      ),
      themeMode: switch (config.themeMode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark || AppThemeMode.oled => ThemeMode.dark,
      },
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
        // 配置派生色板同源。壁纸层在 Host 内、页面之后，
        // 玻璃能采样壁纸做折射。DefaultTextStyle 兜底防黄线回归。
        final brightness = Theme.of(context).brightness;
        final p = Palette.of(context);
        final size = MediaQuery.sizeOf(context);
        final tier = appearance.effectiveGlassTier;
        final media = MediaQuery.of(context);
        // 状态栏图标明暗随主题：浅色主题/浅色壁纸用深色图标，
        // 此前无 overlay style，浅色极光壁纸上白字白图标看不清。
        final overlay = brightness == Brightness.light
            ? SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
              )
            : SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
              );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlay,
          child: AppearanceScope(
            config: config,
            homeLayout: appearance.homeLayout,
            palette: p,
            effectiveGlassTier: tier,
            reduceMotionActive: reduceMotionActive,
            dynamicColorSupported: dynamicSeed != null,
            child: MediaQuery(
              data: media.copyWith(
                disableAnimations:
                    reduceMotionActive || media.disableAnimations,
                // 全局字号缩放：系统缩放 × 配置 fontScale。
                textScaler: config.fontScale == 1
                    ? media.textScaler
                    : TextScaler.linear(
                        (media.textScaler.scale(10) / 10 * config.fontScale)
                            .clamp(0.7, 1.8)
                            .toDouble(),
                      ),
              ),
              child: prism.Theme(
                data: prismTheme(
                  brightness,
                  palette: p,
                  fontFamily: config.fontZh.familyName,
                ),
                child: DefaultTextStyle(
                  style: TextStyle(
                    color: p.textPrimary,
                    decoration: TextDecoration.none,
                    fontFamily: config.fontZh.familyName,
                  ),
                  child: prism.ViewScope(
                    size: size,
                    isMobile: size.width < 600,
                    child: prism.LiquidGlassScope(
                      enabled: tier != GlassTier.off,
                      quality:
                          tier == GlassTier.high || tier == GlassTier.custom
                          ? prism.LiquidGlassQuality.ultra
                          : prism.LiquidGlassQuality.standard,
                      child: prism.LiquidGlassHost(
                        enabled: tier != GlassTier.off,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            WallpaperBackground(
                              config: config,
                              palette: p,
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
            ),
          ),
        );
      },
      home: const HomePage(),
    );
  }
}
