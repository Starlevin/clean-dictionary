import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/platform_files.dart';
import '../data/storage.dart';
import '../providers/providers.dart' show storageProvider;
import 'appearance_config.dart';

/// 外观运行时状态：当前配置 + 首页布局 + 已保存主题预设。
class AppearanceState {
  const AppearanceState({
    this.config = AppearanceConfig.defaults,
    this.homeLayout = HomeLayoutConfig.defaults,
    this.savedPresets = const [],
    this.activePresetName,
    this.sessionDowngradeSteps = 0,
  });

  final AppearanceConfig config;
  final HomeLayoutConfig homeLayout;

  /// 用户保存的主题预设（不含四套内置预设，内置见 AppearancePresets.all）。
  final List<ThemePackage> savedPresets;

  /// 当前生效的预设名（内置或已保存）；手动改动后清空。
  final String? activePresetName;

  /// 自动降级步数（仅会话内，不持久化、不改 config.glassTier）。
  final int sessionDowngradeSteps;

  /// 计入自动降级后的实际玻璃档位。
  GlassTier get effectiveGlassTier =>
      downgradedTier(config.glassTier, sessionDowngradeSteps);

  AppearanceState copyWith({
    AppearanceConfig? config,
    HomeLayoutConfig? homeLayout,
    List<ThemePackage>? savedPresets,
    Object? activePresetName = _unset,
    int? sessionDowngradeSteps,
  }) {
    return AppearanceState(
      config: config ?? this.config,
      homeLayout: homeLayout ?? this.homeLayout,
      savedPresets: savedPresets ?? this.savedPresets,
      activePresetName: identical(activePresetName, _unset)
          ? this.activePresetName
          : activePresetName as String?,
      sessionDowngradeSteps:
          sessionDowngradeSteps ?? this.sessionDowngradeSteps,
    );
  }
}

const Object _unset = Object();

/// 外观配置 Provider：修改立即生效，持久化防抖 300ms。
class AppearanceNotifier extends AsyncNotifier<AppearanceState> {
  Timer? _persistTimer;
  bool _dirty = false;

  /// build 时缓存，onDispose 落盘时不能再用 ref/state。
  Storage? _storage;
  AppearanceState? _lastState;

  @override
  Future<AppearanceState> build() async {
    final storage = await ref.watch(storageProvider.future);
    _storage = storage;
    ref.onDispose(() {
      _persistTimer?.cancel();
      if (_dirty) unawaited(_persistNow());
    });

    var config = AppearanceConfig.defaults;
    var homeLayout = HomeLayoutConfig.defaults;
    String? activePresetName;
    final raw = storage.appearanceJson;
    if (raw != null) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        config = AppearanceConfig.fromJson(m['config']);
        homeLayout = HomeLayoutConfig.fromJson(m['homeLayout']);
        activePresetName = m['activePresetName'] as String?;
      } catch (_) {
        // 损坏的外观 JSON 回退默认，不影响其它数据。
      }
    } else {
      // 全新安装首次默认：经典预设（OLED 纯黑 + 悬浮胶囊底栏），
      // 与首页经典布局对齐；已保存配置走上面分支，显式偏好保留。
      final classic = AppearancePresets.classic();
      config = classic.config;
      homeLayout = classic.homeLayout;
      activePresetName = classic.name;
      // 旧版本迁移：只有 glass_quality 整数档位时映射到 glassTier。
      config = config.copyWith(
        glassTier: switch (storage.glassQuality.clamp(0, 2)) {
          0 => GlassTier.off,
          2 => GlassTier.high,
          _ => GlassTier.standard,
        },
      );
    }
    // 0.11.5 底部胶囊迁移：旧版经典预设默认标准文字栏，用户
    // 反馈底部应是胶囊。仅当经典预设仍激活（从未手动改过
    // 外观，手动改动会清空 activePresetName）且导航为标准栏
    // 时迁为悬浮胶囊；用户显式选的标准/紧凑栏保留不动。
    if (activePresetName == AppearancePresets.classic().name &&
        config.navStyle == NavStyle.standard) {
      config = config.copyWith(
        navStyle: NavStyle.floating,
        navWidthFactor: config.navWidthFactor == 0.94
            ? 0.86
            : config.navWidthFactor,
      );
    }
    // density 双向同步以 config 为准。
    homeLayout = homeLayout.copyWith(density: config.density);

    final presets = <ThemePackage>[];
    final rawPresets = storage.themePresetsJson;
    if (rawPresets != null) {
      try {
        for (final e in jsonDecode(rawPresets) as List) {
          final pkg = _presetFromLocalJson(e);
          if (pkg != null) presets.add(pkg);
        }
      } catch (_) {
        // 损坏的预设列表忽略。
      }
    }
    final initial = AppearanceState(
      config: config,
      homeLayout: homeLayout,
      savedPresets: presets,
      activePresetName: activePresetName,
    );
    _lastState = initial;
    return initial;
  }

  AppearanceState get _current =>
      _lastState ?? state.value ?? const AppearanceState();

  void _emit(AppearanceState next, {bool persist = true}) {
    _lastState = next;
    state = AsyncData(next);
    if (persist) _schedulePersist();
  }

  void _schedulePersist() {
    _dirty = true;
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(_persistNow());
    });
  }

  Future<void> _persistNow() async {
    _persistTimer?.cancel();
    if (!_dirty) return;
    _dirty = false;
    final Storage storage = _storage ?? await ref.read(storageProvider.future);
    final s = _current;
    await storage.saveAppearanceJson(
      jsonEncode({
        'config': s.config.toJson(),
        'homeLayout': s.homeLayout.toJson(),
        'activePresetName': s.activePresetName,
      }),
    );
    await storage.saveThemePresetsJson(
      jsonEncode([for (final p in s.savedPresets) _presetToLocalJson(p)]),
    );
    // 旧档位字段同步，备份/旧版本回退时不丢玻璃设置。
    await storage.setGlassQuality(switch (s.config.glassTier) {
      GlassTier.off => 0,
      GlassTier.high || GlassTier.custom => 2,
      GlassTier.light || GlassTier.standard => 1,
    });
  }

  /// 立即落盘（测试/退出前调用）。
  Future<void> flush() => _persistNow();

  // ---- 配置修改（立即生效） ----

  void updateConfig(AppearanceConfig Function(AppearanceConfig) update) {
    final s = _current;
    final config = update(s.config).sanitized();
    _emit(
      s.copyWith(
        config: config,
        homeLayout: s.homeLayout.copyWith(density: config.density),
        activePresetName: null,
      ),
    );
  }

  void setConfig(AppearanceConfig config) => updateConfig((_) => config);

  void updateHomeLayout(HomeLayoutConfig Function(HomeLayoutConfig) update) {
    final s = _current;
    final layout = update(s.homeLayout).sanitized();
    _emit(
      s.copyWith(
        homeLayout: layout,
        config: s.config.copyWith(density: layout.density),
        activePresetName: null,
      ),
    );
  }

  void setHomeLayout(HomeLayoutConfig layout) =>
      updateHomeLayout((_) => layout);

  // ---- 预设 ----

  /// 应用内置预设（完整 config + homeLayout）。
  void applyPreset(HomePreset preset) =>
      applyThemePackage(AppearancePresets.packageFor(preset));

  /// 应用主题包（内置/已保存/导入的都走这里）。
  void applyThemePackage(ThemePackage pkg) {
    final s = _current;
    _emit(
      s.copyWith(
        config: pkg.config.sanitized(),
        homeLayout: pkg.homeLayout.copyWith(density: pkg.config.density),
        activePresetName: pkg.name,
        sessionDowngradeSteps: 0,
      ),
    );
  }

  /// 把当前外观保存为命名预设（同名覆盖）。
  void saveCurrentAsPreset(
    String name, {
    String author = '',
    String description = '',
  }) {
    final s = _current;
    final pkg = ThemePackage(
      name: name.trim(),
      author: author,
      description: description,
      config: s.config,
      homeLayout: s.homeLayout,
    );
    final presets = [
      for (final p in s.savedPresets)
        if (p.name != pkg.name) p,
      pkg,
    ];
    _emit(s.copyWith(savedPresets: presets, activePresetName: pkg.name));
  }

  void deletePreset(String name) {
    final s = _current;
    _emit(
      s.copyWith(
        savedPresets: [
          for (final p in s.savedPresets)
            if (p.name != name) p,
        ],
        activePresetName: s.activePresetName == name
            ? null
            : s.activePresetName,
      ),
    );
  }

  /// 按名快速切换（先找已保存，再找内置预设）。找不到返回 false。
  bool quickSwitchPreset(String name) {
    for (final p in _current.savedPresets) {
      if (p.name == name) {
        applyThemePackage(p);
        return true;
      }
    }
    for (final p in AppearancePresets.all) {
      if (p.name == name) {
        applyThemePackage(p);
        return true;
      }
    }
    return false;
  }

  /// 导入主题包 JSON 字符串；校验失败返回错误列表，成功返回空列表
  /// 并加入已保存预设（不自动应用，B 部分决定是否立即切换）。
  List<String> importThemePackageJson(String jsonText) {
    Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (_) {
      return ['不是合法的 JSON'];
    }
    final errors = ThemePackage.validateJson(decoded);
    if (errors.isNotEmpty) return errors;
    final pkg = ThemePackage.fromJson(decoded);
    final s = _current;
    _emit(
      s.copyWith(
        savedPresets: [
          for (final p in s.savedPresets)
            if (p.name != pkg.name) p,
          pkg,
        ],
      ),
    );
    return const [];
  }

  /// 导出主题包 JSON（剥离本地壁纸路径，不含用户数据）。
  String? exportThemePackageJson(String name) {
    for (final p in [..._current.savedPresets, ...AppearancePresets.all]) {
      if (p.name == name) {
        return const JsonEncoder.withIndent('  ').convert(p.toJson());
      }
    }
    return null;
  }

  /// 恢复默认外观（保留已保存预设）。
  Future<void> resetToDefault() async {
    final s = _current;
    _emit(AppearanceState(savedPresets: s.savedPresets));
    await flush();
  }

  // ---- 壁纸 ----

  /// 设置图片壁纸并提取主色缓存。文件不存在/解码失败时仍保存路径，
  /// 主色缓存为空（取色回退默认色）。
  Future<void> setWallpaperImage({
    required bool dark,
    required String path,
  }) async {
    int? seed;
    try {
      final bytes = await File(path).readAsBytes();
      seed = await extractDominantColorFromImageBytes(bytes);
    } catch (_) {
      seed = null;
    }
    updateConfig((c) {
      final wallpaper = c
          .wallpaperFor(dark: dark)
          .copyWith(kind: WallpaperKind.image, path: path, builtinId: null);
      return dark
          ? c.copyWith(wallpaperDark: wallpaper, wallpaperSeedDark: seed)
          : c.copyWith(wallpaperLight: wallpaper, wallpaperSeedLight: seed);
    });
  }

  /// 系统选图 -> 设置壁纸。用户取消/平台不支持返回 false。
  Future<bool> pickAndSetWallpaper({required bool dark}) async {
    final path = await PlatformFiles.pickWallpaperImage();
    if (path == null) return false;
    await setWallpaperImage(dark: dark, path: path);
    return true;
  }

  void clearWallpaper({required bool dark}) {
    updateConfig(
      (c) => dark
          ? c.copyWith(
              wallpaperDark: WallpaperConfig.none,
              wallpaperSeedDark: null,
            )
          : c.copyWith(
              wallpaperLight: WallpaperConfig.none,
              wallpaperSeedLight: null,
            ),
    );
  }

  // ---- 自动降级 ----

  /// 掉帧时由 main 的帧计时监控调用：会话内降一档（不改持久化配置）。
  void sessionDowngrade() {
    final s = _current;
    if (!s.config.autoDowngrade) return;
    if (s.effectiveGlassTier == GlassTier.off) return;
    if (s.sessionDowngradeSteps >= 3) return;
    _emit(
      s.copyWith(sessionDowngradeSteps: s.sessionDowngradeSteps + 1),
      persist: false,
    );
  }

  // 本地预设 JSON：与导出格式相同，但保留本地壁纸图片路径。
  Map<String, dynamic> _presetToLocalJson(ThemePackage pkg) {
    final json = pkg.toJson();
    final config = Map<String, dynamic>.from(json['config'] as Map);
    config['wallpaperLight'] = pkg.config.wallpaperLight.toJson();
    config['wallpaperDark'] = pkg.config.wallpaperDark.toJson();
    if (pkg.config.wallpaperSeedLight != null) {
      config['wallpaperSeedLight'] = pkg.config.wallpaperSeedLight;
    }
    if (pkg.config.wallpaperSeedDark != null) {
      config['wallpaperSeedDark'] = pkg.config.wallpaperSeedDark;
    }
    json['config'] = config;
    return json;
  }

  ThemePackage? _presetFromLocalJson(Object? json) {
    if (ThemePackage.validateJson(json).isNotEmpty) return null;
    final m = (json as Map).map((k, v) => MapEntry('$k', v));
    return ThemePackage(
      name: (m['name'] as String).trim(),
      author: m['author'] as String? ?? '',
      description: m['description'] as String? ?? '',
      config: AppearanceConfig.fromJson(m['config']),
      homeLayout: HomeLayoutConfig.fromJson(m['homeLayout']),
    );
  }
}

final appearanceProvider =
    AsyncNotifierProvider<AppearanceNotifier, AppearanceState>(
      AppearanceNotifier.new,
    );

/// 同步便捷入口：配置未加载完时返回默认值，组件可直接 watch。
final appearanceStateProvider = Provider<AppearanceState>(
  (ref) => ref.watch(appearanceProvider).value ?? const AppearanceState(),
);

final appearanceConfigProvider = Provider<AppearanceConfig>(
  (ref) => ref.watch(appearanceStateProvider).config,
);

final homeLayoutProvider = Provider<HomeLayoutConfig>(
  (ref) => ref.watch(appearanceStateProvider).homeLayout,
);

/// 系统动态取色种子（ARGB int）。Android 12+ 返回系统色板主色，
/// 不支持的平台/版本返回 null —— B 部分据此隐藏动态取色开关，
/// 不做假开关。
/// 基础验收版已移除 dynamic_color 依赖（离线构建缺其原生构件），
/// 系统动态取色回退为固定配色；配置项保留，恢复依赖后接回。
final dynamicSeedProvider = FutureProvider<int?>((ref) async => null);

/// 当前亮度下实际生效的主题种子色（ARGB int），null = 默认色板。
/// 优先级：自定义 brandColor > 壁纸取色 > 系统动态色。
int? resolveSeedColor(
  AppearanceConfig config, {
  required Brightness brightness,
  int? dynamicSeed,
}) {
  if (config.brandColor != null) return config.brandColor;
  final dark = brightness == Brightness.dark;
  if (config.useWallpaperColor) {
    final seed = config.wallpaperSeedFor(dark: dark);
    if (seed != null) return seed;
  }
  if (config.useDynamicColor && dynamicSeed != null) return dynamicSeed;
  return null;
}
