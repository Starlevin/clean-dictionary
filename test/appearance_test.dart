import 'dart:convert';
import 'dart:typed_data';

import 'package:clean_dictionary/appearance/appearance_scope.dart';
import 'package:clean_dictionary/appearance/wallpaper_layer.dart';
import 'package:clean_dictionary/design_tokens.dart';
import 'package:clean_dictionary/theme.dart';
import 'package:clean_dictionary/widgets/glass.dart';
import 'package:clean_dictionary/providers/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('序列化往返', () {
    test('AppearanceConfig 全字段往返一致', () {
      const config = AppearanceConfig(
        themeMode: AppThemeMode.oled,
        brandColor: 0xFF3366CC,
        useDynamicColor: true,
        useWallpaperColor: true,
        wallpaperLight: WallpaperConfig(
          kind: WallpaperKind.builtin,
          builtinId: 'sunset',
          brightness: 0.2,
          blur: 6,
          scrim: 0.4,
          scale: 1.5,
          offsetX: -0.3,
          offsetY: 0.4,
        ),
        wallpaperDark: WallpaperConfig(
          kind: WallpaperKind.image,
          path: '/data/wallpapers/a.jpg',
          scrim: 0.5,
        ),
        wallpaperSeedDark: 0xFF224466,
        glassTier: GlassTier.custom,
        glassOpacity: 0.35,
        refraction: 90,
        blur: 5,
        thickness: 30,
        rimHighlight: 0.8,
        dispersion: 0.4,
        tintColor: 0xFFDDE8FF,
        shadowStrength: 1.4,
        cornerRadius: 18,
        springStrength: 0.9,
        navStyle: NavStyle.compact,
        navIconOnly: true,
        navWidthFactor: 0.8,
        navHeight: 56,
        navMargin: 10,
        fontEn: FontChoice.serif,
        fontZh: FontChoice.rounded,
        fontWord: FontChoice.mono,
        fontScale: 1.15,
        lineHeight: 1.7,
        definitionSpacing: 14,
        density: UiDensity.comfortable,
        detailBackground: DetailBackground.solid,
        detailBackgroundColor: 0xFFF7F0E3,
        reduceMotion: ReduceMotion.on,
        autoDowngrade: false,
      );
      final restored = AppearanceConfig.fromJson(
        jsonDecode(jsonEncode(config.toJson())),
      );
      expect(restored, config);
      expect(restored.version, AppearanceConfig.currentVersion);
    });

    test('HomeLayoutConfig 往返一致（模块顺序/可见性保留）', () {
      const layout = HomeLayoutConfig(
        preset: HomePreset.classic,
        modules: [
          HomeModuleConfig(id: HomeModuleId.dailyWord, visible: false),
          HomeModuleConfig(id: HomeModuleId.welcome, visible: false),
          HomeModuleConfig(id: HomeModuleId.recent),
          // 基础版无提示词模块：sanitized 强制隐藏，往返以隐藏为准。
          HomeModuleConfig(id: HomeModuleId.prompts, visible: false),
          HomeModuleConfig(id: HomeModuleId.quickActions),
          HomeModuleConfig(id: HomeModuleId.progress, visible: false),
        ],
        quickActions: [QuickActionIds.learn, QuickActionIds.translate],
        dailyWordSize: DailyWordSize.large,
        recentCount: 3,
        welcomeText: '早上好',
        defaultTab: 1,
        density: UiDensity.compact,
      );
      final restored = HomeLayoutConfig.fromJson(
        jsonDecode(jsonEncode(layout.toJson())),
      );
      expect(restored, layout);
    });

    test('ThemePackage 往返一致且剥离本地壁纸路径', () {
      final pkg = AppearancePresets.wallpaperGlass();
      final restored = ThemePackage.fromJson(
        jsonDecode(jsonEncode(pkg.toJson())),
      );
      expect(restored, pkg);

      const withImage = ThemePackage(
        name: '我的主题',
        config: AppearanceConfig(
          wallpaperLight: WallpaperConfig(
            kind: WallpaperKind.image,
            path: '/private/secret/photo.jpg',
          ),
        ),
        homeLayout: HomeLayoutConfig.defaults,
      );
      final exported = jsonEncode(withImage.toJson());
      expect(exported, isNot(contains('/private/secret')));
      final imported = ThemePackage.fromJson(jsonDecode(exported));
      expect(imported.config.wallpaperLight.kind, WallpaperKind.none);
    });
  });

  group('迁移与容错', () {
    test('空/非法 JSON 回退默认', () {
      expect(AppearanceConfig.fromJson(null), AppearanceConfig.defaults);
      expect(AppearanceConfig.fromJson('junk'), AppearanceConfig.defaults);
      expect(AppearanceConfig.fromJson({}), AppearanceConfig.defaults);
      expect(HomeLayoutConfig.fromJson(null), HomeLayoutConfig.defaults);
    });

    test('缺字段补默认、非法枚举与类型回退', () {
      final config = AppearanceConfig.fromJson({
        'themeMode': 'rainbow',
        'glassTier': 99,
        'fontScale': 'big',
        'useDynamicColor': 'yes',
        'brandColor': '#3366CC',
      });
      expect(config.themeMode, AppThemeMode.light); // 非法值回退默认浅色
      expect(config.glassTier, GlassTier.off);
      expect(config.fontScale, 1);
      expect(config.useDynamicColor, isFalse);
      expect(config.brandColor, 0xFF3366CC);
    });

    test('v0 旧键迁移：glassQuality / darkMode / brand', () {
      final config = AppearanceConfig.fromJson({
        'glassQuality': 2,
        'darkMode': true,
        'brand': 0xFF112233,
      });
      expect(config.glassTier, GlassTier.high);
      expect(config.themeMode, AppThemeMode.dark);
      expect(config.brandColor, 0xFF112233);
      expect(
        AppearanceConfig.fromJson({'glassQuality': 0}).glassTier,
        GlassTier.off,
      );
    });

    test('数值超范围 clamp，NaN 回退默认', () {
      final config = AppearanceConfig.fromJson({
        'glassOpacity': 5,
        'refraction': -10,
        'fontScale': double.nan,
        'cornerRadius': 999,
        'navWidthFactor': 0.1,
      });
      expect(config.glassOpacity, AppearanceRanges.glassOpacity.max);
      expect(config.refraction, 0);
      expect(config.fontScale, 1);
      expect(config.cornerRadius, AppearanceRanges.cornerRadius.max);
      expect(config.navWidthFactor, AppearanceRanges.navWidthFactor.min);

      final layout = HomeLayoutConfig.fromJson({
        'recentCount': 500,
        'defaultTab': -3,
        'welcomeText': '   ',
      });
      expect(layout.recentCount, AppearanceRanges.recentCount.max);
      expect(layout.defaultTab, 0);
      expect(layout.welcomeText, HomeLayoutConfig.defaults.welcomeText);
    });

    test('未知壁纸 id / 空图片路径降为 none；模块去重补全', () {
      final config = AppearanceConfig.fromJson({
        'wallpaperLight': {'kind': 'builtin', 'builtinId': 'nope'},
        'wallpaperDark': {'kind': 'image', 'path': ''},
      });
      expect(config.wallpaperLight.kind, WallpaperKind.none);
      expect(config.wallpaperDark.kind, WallpaperKind.none);

      final layout = HomeLayoutConfig.fromJson({
        'modules': [
          {'id': 'recent', 'visible': true},
          {'id': 'recent', 'visible': false},
          {'id': 'unknownModule', 'visible': true},
        ],
        'quickActions': ['learn', 'learn', 'hackThePlanet'],
      });
      expect(layout.modules.length, HomeModuleId.values.length);
      expect(layout.modules.first.id, HomeModuleId.recent);
      expect(
        layout.modules.map((m) => m.id).toSet().length,
        HomeModuleId.values.length,
      );
      expect(layout.quickActions, [QuickActionIds.learn]);
    });

    test('copyWith 也 clamp', () {
      final config = AppearanceConfig.defaults.copyWith(
        glassOpacity: 2,
        fontScale: 0.1,
      );
      expect(config.glassOpacity, AppearanceRanges.glassOpacity.max);
      expect(config.fontScale, AppearanceRanges.fontScale.min);
    });
  });

  group('主题包校验', () {
    Map<String, dynamic> validPackage() =>
        jsonDecode(jsonEncode(AppearancePresets.classic().toJson()))
            as Map<String, dynamic>;

    test('含个人信息字段被拒绝（任意嵌套）', () {
      for (final key in [
        'apiKey',
        'favorites',
        'history',
        'password',
        'aiConfigs',
      ]) {
        final pkg = validPackage();
        (pkg['config'] as Map<String, dynamic>)[key] = 'secret';
        expect(ThemePackage.validateJson(pkg), isNotEmpty, reason: key);
        expect(ThemePackage.tryParse(pkg), isNull, reason: key);
      }
      final nested = validPackage();
      nested['extra'] = {
        'deep': [
          {'token': 'abc'},
        ],
      };
      expect(ThemePackage.validateJson(nested), isNotEmpty);
    });

    test('版本超出范围 / 缺名称 / 缺 config 被拒绝', () {
      final future = validPackage()..['version'] = 99;
      expect(ThemePackage.validateJson(future), isNotEmpty);
      final noName = validPackage()..['name'] = '  ';
      expect(ThemePackage.validateJson(noName), isNotEmpty);
      final noConfig = validPackage()..remove('config');
      expect(ThemePackage.validateJson(noConfig), isNotEmpty);
      expect(ThemePackage.validateJson('not a map'), isNotEmpty);
      expect(
        () => ThemePackage.fromJson(future),
        throwsA(isA<FormatException>()),
      );
    });

    test('导入时参数 clamp 到合法范围', () {
      final pkg = validPackage();
      (pkg['config'] as Map<String, dynamic>)['glassOpacity'] = 42;
      final parsed = ThemePackage.fromJson(pkg);
      expect(parsed.config.glassOpacity, AppearanceRanges.glassOpacity.max);
    });
  });

  group('壁纸取色', () {
    test('主色提取：饱和色胜过大面积灰白', () {
      final samples = <int>[
        ...List.filled(100, 0xFFF2F2F2),
        ...List.filled(60, 0xFF2060C0),
      ];
      final dominant = extractDominantColor(samples)!;
      // 蓝色桶胜出（灰白饱和度低被降权）。
      expect((dominant >> 16) & 0xFF, lessThan(0x60));
      expect(dominant & 0xFF, greaterThan(0x90));
    });

    test('空样本/全透明返回 null；RGBA 字节提取一致', () {
      expect(extractDominantColor(const []), isNull);
      expect(extractDominantColor(const [0x00112233]), isNull);
      final rgba = Uint8List.fromList([
        for (var i = 0; i < 50; i++) ...[32, 96, 192, 255],
        for (var i = 0; i < 10; i++) ...[240, 240, 240, 255],
      ]);
      final dominant = extractDominantColorFromRgba(rgba, stride: 1)!;
      expect((dominant >> 16) & 0xFF, 32);
      expect((dominant >> 8) & 0xFF, 96);
      expect(dominant & 0xFF, 192);
    });
  });

  group('预设完整性', () {
    test('三套预设参数合法、模块齐全、密度同步（旧 AI 预设迁移经典）', () {
      expect(
        AppearancePresets.packageFor(HomePreset.ai).homeLayout.preset,
        HomePreset.classic,
      );
      for (final preset in [
        HomePreset.classic,
        HomePreset.wallpaperGlass,
        HomePreset.paper,
      ]) {
        final pkg = AppearancePresets.packageFor(preset);
        expect(pkg.name, isNotEmpty);
        expect(pkg.config, pkg.config.sanitized());
        expect(
          pkg.homeLayout.modules.map((m) => m.id).toSet(),
          HomeModuleId.values.toSet(),
        );
        expect(pkg.homeLayout.density, pkg.config.density);
        expect(pkg.homeLayout.preset, preset);
        for (final id in pkg.homeLayout.quickActions) {
          expect(QuickActionIds.all, contains(id));
        }
        // 预设可完整序列化往返。
        expect(
          ThemePackage.fromJson(jsonDecode(jsonEncode(pkg.toJson()))),
          pkg,
        );
      }
    });

    test('预设特征：paper 关玻璃衬线、wallpaperGlass 高质量+壁纸、classic 浅色标准', () {
      final paper = AppearancePresets.paper();
      expect(paper.config.glassTier, GlassTier.off);
      expect(paper.config.fontZh, FontChoice.serif);
      expect(paper.config.brandColor, isNotNull);

      final wg = AppearancePresets.wallpaperGlass();
      expect(wg.config.glassTier, GlassTier.high);
      expect(wg.config.wallpaperLight.isActive, isTrue);
      expect(wg.config.wallpaperDark.isActive, isTrue);
      expect(wg.config.useWallpaperColor, isTrue);

      expect(AppearancePresets.classic().config.density, UiDensity.standard);
      expect(AppearancePresets.classic().config.themeMode, AppThemeMode.light);
      expect(AppearancePresets.classic().config.glassTier, GlassTier.off);
      expect(AppearancePresets.classic().config.navStyle, NavStyle.standard);
      // 旧 AI 预设迁移为经典，首模块为快捷入口。
      expect(
        AppearancePresets.packageFor(HomePreset.ai).homeLayout.modules.first.id,
        HomeModuleId.quickActions,
      );
    });

    test('档位有效参数与自动降级', () {
      expect(
        effectiveGlassParams(
          AppearanceConfig.defaults.copyWith(glassTier: GlassTier.off),
        ),
        isNull,
      );
      final light = effectiveGlassParams(
        AppearanceConfig.defaults.copyWith(glassTier: GlassTier.light),
      )!;
      final standard = effectiveGlassParams(
        AppearanceConfig.defaults.copyWith(glassTier: GlassTier.standard),
      )!;
      expect(light.refraction, lessThan(standard.refraction));
      expect(light.opacity, greaterThan(standard.opacity));

      final custom = effectiveGlassParams(
        AppearanceConfig.defaults.copyWith(
          glassTier: GlassTier.custom,
          refraction: 111,
          dispersion: 0.7,
        ),
      )!;
      expect(custom.refraction, 111);
      expect(custom.dispersion, 0.7);

      expect(downgradedTier(GlassTier.custom, 1), GlassTier.standard);
      expect(downgradedTier(GlassTier.high, 2), GlassTier.light);
      expect(downgradedTier(GlassTier.standard, 9), GlassTier.off);
      expect(downgradedTier(GlassTier.high, 0), GlassTier.high);
    });
  });

  group('Palette 派生', () {
    test('种子色派生品牌色，OLED 背景纯黑，近灰种子回退默认', () {
      final light = Palette.fromSeed(
        const Color(0xFFD96C4A),
        brightness: Brightness.light,
      );
      expect(light.brand, isNot(Palette.light.brand));
      expect(light.textPrimary, Palette.light.textPrimary);

      final oled = Palette.fromSeed(
        const Color(0xFFD96C4A),
        brightness: Brightness.dark,
        oled: true,
      );
      expect(oled.background, const Color(0xFF000000));

      final grey = Palette.fromSeed(
        const Color(0xFF808080),
        brightness: Brightness.light,
      );
      expect(grey, Palette.light);
    });

    test('种子色优先级：brandColor > 壁纸 > 动态', () {
      const base = AppearanceConfig(
        useDynamicColor: true,
        useWallpaperColor: true,
        wallpaperLight: WallpaperConfig(
          kind: WallpaperKind.builtin,
          builtinId: 'sunset',
        ),
      );
      expect(
        resolveSeedColor(
          base,
          brightness: Brightness.light,
          dynamicSeed: 0xFF0000FF,
        ),
        BuiltinWallpapers.sunset.dominantLight,
      );
      expect(
        resolveSeedColor(
          base.copyWith(brandColor: 0xFF123456),
          brightness: Brightness.light,
          dynamicSeed: 0xFF0000FF,
        ),
        0xFF123456,
      );
      expect(
        resolveSeedColor(
          const AppearanceConfig(useDynamicColor: true),
          brightness: Brightness.dark,
          dynamicSeed: 0xFF0000FF,
        ),
        0xFF0000FF,
      );
      expect(
        resolveSeedColor(base, brightness: Brightness.dark),
        isNull,
        reason: '深色无壁纸且无动态种子时回退默认',
      );
    });
  });

  group('AppearanceProvider', () {
    late ProviderContainer container;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      container = ProviderContainer();
    });

    tearDown(() => container.dispose());

    test('旧 glass_quality 迁移为 glassTier', () async {
      SharedPreferences.setMockInitialValues({'glass_quality': 2});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final state = await c.read(appearanceProvider.future);
      expect(state.config.glassTier, GlassTier.high);
    });

    test('修改立即生效、防抖后落盘、密度双向同步', () async {
      await container.read(appearanceProvider.future);
      final notifier = container.read(appearanceProvider.notifier);
      notifier.updateConfig(
        (c) => c.copyWith(
          themeMode: AppThemeMode.dark,
          density: UiDensity.compact,
        ),
      );
      // 立即生效（不等落盘）。
      var state = container.read(appearanceStateProvider);
      expect(state.config.themeMode, AppThemeMode.dark);
      expect(state.homeLayout.density, UiDensity.compact);

      await Future<void>.delayed(const Duration(milliseconds: 400));
      final prefs = await SharedPreferences.getInstance();
      final saved =
          jsonDecode(prefs.getString('appearance_state_v1')!)
              as Map<String, dynamic>;
      expect((saved['config'] as Map)['themeMode'], 'dark');

      notifier.updateHomeLayout(
        (l) => l.copyWith(density: UiDensity.comfortable),
      );
      state = container.read(appearanceStateProvider);
      expect(state.config.density, UiDensity.comfortable);
    });

    test('预设保存/快速切换/删除/恢复默认', () async {
      await container.read(appearanceProvider.future);
      final notifier = container.read(appearanceProvider.notifier);

      notifier.applyPreset(HomePreset.paper);
      var state = container.read(appearanceStateProvider);
      expect(state.config.glassTier, GlassTier.off);
      expect(state.activePresetName, '纸感阅读');

      notifier.saveCurrentAsPreset('我的纸感');
      notifier.applyPreset(HomePreset.ai);
      expect(
        container.read(appearanceStateProvider).config.glassTier,
        GlassTier.off,
      );

      expect(notifier.quickSwitchPreset('我的纸感'), isTrue);
      state = container.read(appearanceStateProvider);
      expect(state.config.glassTier, GlassTier.off);
      expect(state.savedPresets.map((p) => p.name), contains('我的纸感'));

      notifier.deletePreset('我的纸感');
      expect(notifier.quickSwitchPreset('我的纸感'), isFalse);

      await notifier.resetToDefault();
      state = container.read(appearanceStateProvider);
      expect(state.config, AppearanceConfig.defaults);
      expect(state.activePresetName, isNull);
    });

    test('导入主题包拒绝个人信息、导出不含本地路径', () async {
      await container.read(appearanceProvider.future);
      final notifier = container.read(appearanceProvider.notifier);

      final bad = jsonEncode({
        'name': '坏包',
        'version': 1,
        'config': {'apiKey': 'sk-secret'},
        'homeLayout': {},
      });
      expect(notifier.importThemePackageJson(bad), isNotEmpty);
      expect(container.read(appearanceStateProvider).savedPresets, isEmpty);

      final good = notifier.exportThemePackageJson('壁纸玻璃');
      expect(good, isNotNull);
      expect(notifier.importThemePackageJson(good!), isEmpty);
      expect(
        container.read(appearanceStateProvider).savedPresets.single.name,
        '壁纸玻璃',
      );
    });

    test('glassQualityProvider 兼容视图双向映射', () async {
      await container.read(appearanceProvider.future);
      expect(
        await container.read(glassQualityProvider.future),
        GlassQuality.off,
      );
      await container
          .read(glassQualityProvider.notifier)
          .set(GlassQuality.ultra);
      expect(
        container.read(appearanceStateProvider).config.glassTier,
        GlassTier.high,
      );
      expect(
        await container.read(glassQualityProvider.future),
        GlassQuality.ultra,
      );
    });

    testWidgets('壁纸层 + 玻璃表面 + Scope 渲染冒烟（custom 档）', (tester) async {
      final pkg = AppearancePresets.wallpaperGlass();
      final config = pkg.config.copyWith(
        glassTier: GlassTier.custom,
        dispersion: 0.5,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appearanceStateProvider.overrideWithValue(
              AppearanceState(config: config, homeLayout: pkg.homeLayout),
            ),
          ],
          child: MaterialApp(
            theme: appTheme(Brightness.light, config: config),
            home: Builder(
              builder: (context) => AppearanceScope(
                config: config,
                homeLayout: pkg.homeLayout,
                palette: Palette.of(context),
                effectiveGlassTier: GlassTier.custom,
                reduceMotionActive: false,
                dynamicColorSupported: false,
                child: Scaffold(
                  body: Stack(
                    fit: StackFit.expand,
                    children: [
                      WallpaperBackground(
                        config: config,
                        palette: Palette.of(context),
                        brightness: Brightness.light,
                      ),
                      const Center(
                        child: GlassSurface(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('glass'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('glass'), findsOneWidget);
      expect(find.byType(WallpaperBackground), findsOneWidget);
      expect(tester.takeException(), isNull);
      // 壁纸激活时脚手架透明，壁纸才能透出。
      final theme = Theme.of(tester.element(find.byType(Scaffold)));
      expect(theme.scaffoldBackgroundColor, Colors.transparent);
    });

    test('自动降级只降会话档位不改配置', () async {
      await container.read(appearanceProvider.future);
      final notifier = container.read(appearanceProvider.notifier);
      notifier.updateConfig((c) => c.copyWith(glassTier: GlassTier.high));
      notifier.sessionDowngrade();
      final state = container.read(appearanceStateProvider);
      expect(state.config.glassTier, GlassTier.high);
      expect(state.effectiveGlassTier, GlassTier.standard);
    });
  });
}
