import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Lexisle 外观配置引擎核心（第四阶段 A 部分）。
///
/// 本文件只放可序列化的数据模型、校验/迁移、预设与壁纸取色纯函数，
/// 不依赖 Material 组件；颜色一律用 ARGB int 表示，方便主题包
/// 导入导出与单元测试。UI（设置页/首页布局）在 B 部分消费这里的契约。

// ---------------------------------------------------------------------------
// 枚举
// ---------------------------------------------------------------------------

/// 主题模式。oled = 深色 + 纯黑背景（省电/高对比）。
enum AppThemeMode { system, light, dark, oled }

/// 玻璃档位：
/// - off：轻量原生表面，不启用 prism_ui 液态玻璃；
/// - light：prism standard 质量 + 弱参数（更不透明、折射弱）；
/// - standard：prism standard 质量 + 默认参数；
/// - high：prism ultra 质量 + 默认参数；
/// - custom：prism ultra 质量 + 高级参数（glassOpacity 等字段）。
enum GlassTier { off, light, standard, high, custom }

/// 底部导航形态（布局由 B 部分实现，配置在此）。
enum NavStyle { floating, standard, compact }

/// 字体选择。映射到 Android 系统字体族名，不打包字体文件。
enum FontChoice { system, sans, serif, mono, rounded, condensed }

extension FontChoiceFamily on FontChoice {
  /// 系统字体族名；system 返回 null（跟随系统默认）。
  String? get familyName => switch (this) {
    FontChoice.system => null,
    FontChoice.sans => 'sans-serif',
    FontChoice.serif => 'serif',
    FontChoice.mono => 'monospace',
    FontChoice.rounded => 'sans-serif-rounded',
    FontChoice.condensed => 'sans-serif-condensed',
  };

  String get labelZh => switch (this) {
    FontChoice.system => '系统默认',
    FontChoice.sans => '无衬线',
    FontChoice.serif => '衬线',
    FontChoice.mono => '等宽',
    FontChoice.rounded => '圆体',
    FontChoice.condensed => '窄体',
  };
}

/// 界面密度。
enum UiDensity { compact, standard, comfortable }

/// 详情页背景：跟随全局 / 独立纯色 / 壁纸。
enum DetailBackground { follow, solid, wallpaper }

/// 减少动态效果：跟随系统 / 开 / 关。
enum ReduceMotion { system, on, off }

/// 壁纸来源。
enum WallpaperKind { none, builtin, image }

/// 首页预设。
enum HomePreset { classic, ai, wallpaperGlass, paper, minimal, study }

/// 每日一词模块尺寸。
enum DailyWordSize { small, medium, large }

/// 首页模块 id（有序列表中的元素）。
enum HomeModuleId {
  welcome,
  prompts,
  quickActions,
  dailyWord,
  recent,
  progress,
}

/// 快捷入口 id 常量（HomeLayoutConfig.quickActions 存字符串 id 列表，
/// 便于以后增删入口而不破坏已保存的主题包）。
abstract final class QuickActionIds {
  static const translate = 'translate';
  static const dailyWord = 'dailyWord';
  static const randomWord = 'randomWord';
  static const learn = 'learn';
  static const favorites = 'favorites';
  static const history = 'history';
  static const aiChat = 'aiChat';
  static const prompts = 'prompts';
  static const appearance = 'appearance';
  static const settings = 'settings';

  static const all = [
    translate,
    randomWord,
    learn,
    favorites,
    history,
    appearance,
    settings,
  ];

  static const labelsZh = {
    translate: '翻译',
    randomWord: '随机一词',
    learn: '词汇学习',
    favorites: '生词本',
    history: '历史',
    appearance: '外观',
    settings: '全部功能',
  };
}

/// 内置壁纸元数据。渐变色面由 wallpaper_layer.dart 程序绘制，
/// dominantColor 供「壁纸取色」在无图片文件时直接使用。
class BuiltinWallpaper {
  const BuiltinWallpaper({
    required this.id,
    required this.nameZh,
    required this.dominantLight,
    required this.dominantDark,
  });

  final String id;
  final String nameZh;
  final int dominantLight;
  final int dominantDark;
}

abstract final class BuiltinWallpapers {
  static const aurora = BuiltinWallpaper(
    id: 'aurora',
    nameZh: '极光',
    dominantLight: 0xFF2E7D9B,
    dominantDark: 0xFF3FA7C4,
  );
  static const sunset = BuiltinWallpaper(
    id: 'sunset',
    nameZh: '晚霞',
    dominantLight: 0xFFD96C4A,
    dominantDark: 0xFFE88A63,
  );
  static const forest = BuiltinWallpaper(
    id: 'forest',
    nameZh: '林间',
    dominantLight: 0xFF3E7C4F,
    dominantDark: 0xFF5FA878,
  );
  static const ink = BuiltinWallpaper(
    id: 'ink',
    nameZh: '墨蓝',
    dominantLight: 0xFF3D4E7A,
    dominantDark: 0xFF6E83B8,
  );
  static const rose = BuiltinWallpaper(
    id: 'rose',
    nameZh: '蔷薇',
    dominantLight: 0xFFB8547A,
    dominantDark: 0xFFD67FA0,
  );
  static const paperWarm = BuiltinWallpaper(
    id: 'paperWarm',
    nameZh: '暖纸',
    dominantLight: 0xFFB07B45,
    dominantDark: 0xFFC99A63,
  );

  static const all = [aurora, sunset, forest, ink, rose, paperWarm];

  static BuiltinWallpaper? byId(String? id) {
    for (final w in all) {
      if (w.id == id) return w;
    }
    return null;
  }
}

// ---------------------------------------------------------------------------
// 参数范围（B 部分滑杆直接用，保证 UI 与校验同源）
// ---------------------------------------------------------------------------

abstract final class AppearanceRanges {
  static const glassOpacity = (min: 0.05, max: 0.95);
  static const refraction = (min: 0.0, max: 140.0);
  static const blur = (min: 0.0, max: 24.0);
  static const thickness = (min: 0.0, max: 48.0);
  static const rimHighlight = (min: 0.0, max: 1.0);
  static const dispersion = (min: 0.0, max: 1.0);
  static const shadowStrength = (min: 0.0, max: 2.0);
  static const cornerRadius = (min: 0.0, max: 36.0);
  static const springStrength = (min: 0.0, max: 1.0);
  static const navWidthFactor = (min: 0.5, max: 1.0);
  static const navHeight = (min: 48.0, max: 88.0);
  static const navMargin = (min: 0.0, max: 32.0);
  static const fontScale = (min: 0.85, max: 1.3);
  static const lineHeight = (min: 1.2, max: 2.0);
  static const definitionSpacing = (min: 0.0, max: 24.0);
  static const wallpaperBrightness = (min: -1.0, max: 1.0);
  static const wallpaperBlur = (min: 0.0, max: 40.0);
  static const wallpaperScrim = (min: 0.0, max: 0.85);
  static const wallpaperScale = (min: 1.0, max: 3.0);
  static const wallpaperOffset = (min: -1.0, max: 1.0);
  static const recentCount = (min: 0, max: 20);
  static const defaultTab = (min: 0, max: 2);
}

// ---------------------------------------------------------------------------
// 容错解析工具
// ---------------------------------------------------------------------------

double _clampD(Object? v, double fallback, ({double min, double max}) range) {
  final d = v is num ? v.toDouble() : double.tryParse('$v');
  if (d == null || d.isNaN || d.isInfinite) return fallback;
  return d.clamp(range.min, range.max).toDouble();
}

int _clampI(Object? v, int fallback, ({int min, int max}) range) {
  final i = v is num ? v.toInt() : int.tryParse('$v');
  if (i == null) return fallback;
  return i.clamp(range.min, range.max).toInt();
}

bool _asBool(Object? v, bool fallback) => v is bool ? v : fallback;

int? _asColor(Object? v) {
  if (v is num) return v.toInt() & 0xFFFFFFFF;
  if (v is String) {
    final s = v.replaceFirst('#', '');
    final parsed = int.tryParse(s, radix: 16);
    if (parsed == null) return null;
    return (s.length <= 6 ? 0xFF000000 | parsed : parsed) & 0xFFFFFFFF;
  }
  return null;
}

T _enumByName<T extends Enum>(List<T> values, Object? v, T fallback) {
  if (v is String) {
    for (final e in values) {
      if (e.name == v) return e;
    }
  }
  if (v is num) {
    final i = v.toInt();
    if (i >= 0 && i < values.length) return values[i];
  }
  return fallback;
}

Map<String, dynamic> _asMap(Object? v) =>
    v is Map ? v.map((k, val) => MapEntry('$k', val)) : const {};

const Object _unset = Object();

// ---------------------------------------------------------------------------
// 壁纸配置（深/浅各一份）
// ---------------------------------------------------------------------------

class WallpaperConfig {
  const WallpaperConfig({
    this.kind = WallpaperKind.none,
    this.builtinId,
    this.path,
    this.brightness = 0,
    this.blur = 0,
    this.scrim = 0.25,
    this.scale = 1,
    this.offsetX = 0,
    this.offsetY = 0,
  });

  final WallpaperKind kind;

  /// kind == builtin 时的内置壁纸 id（见 BuiltinWallpapers）。
  final String? builtinId;

  /// kind == image 时的应用目录内图片路径。
  final String? path;

  /// -1（压暗）.. 1（提亮），0 为原样。
  final double brightness;

  /// 背景模糊半径（逻辑像素）。
  final double blur;

  /// 蒙层强度 0..0.85；复杂背景时渲染层还会自动补最低蒙层保对比度。
  final double scrim;

  /// 裁剪缩放 1..3 与焦点偏移 -1..1（UI 在 B 部分，配置层先支持）。
  final double scale;
  final double offsetX;
  final double offsetY;

  static const none = WallpaperConfig();

  bool get isActive =>
      (kind == WallpaperKind.builtin &&
          BuiltinWallpapers.byId(builtinId) != null) ||
      (kind == WallpaperKind.image && (path?.isNotEmpty ?? false));

  WallpaperConfig copyWith({
    WallpaperKind? kind,
    Object? builtinId = _unset,
    Object? path = _unset,
    double? brightness,
    double? blur,
    double? scrim,
    double? scale,
    double? offsetX,
    double? offsetY,
  }) {
    return WallpaperConfig(
      kind: kind ?? this.kind,
      builtinId: identical(builtinId, _unset)
          ? this.builtinId
          : builtinId as String?,
      path: identical(path, _unset) ? this.path : path as String?,
      brightness: brightness ?? this.brightness,
      blur: blur ?? this.blur,
      scrim: scrim ?? this.scrim,
      scale: scale ?? this.scale,
      offsetX: offsetX ?? this.offsetX,
      offsetY: offsetY ?? this.offsetY,
    ).sanitized();
  }

  /// 范围 clamp + 非法组合回退（未知 builtinId / 空 path 降为 none）。
  WallpaperConfig sanitized() {
    var k = kind;
    var id = builtinId;
    var p = path;
    if (k == WallpaperKind.builtin && BuiltinWallpapers.byId(id) == null) {
      k = WallpaperKind.none;
      id = null;
    }
    if (k == WallpaperKind.image && (p == null || p.isEmpty)) {
      k = WallpaperKind.none;
      p = null;
    }
    return WallpaperConfig(
      kind: k,
      builtinId: id,
      path: p,
      brightness: _clampD(brightness, 0, AppearanceRanges.wallpaperBrightness),
      blur: _clampD(blur, 0, AppearanceRanges.wallpaperBlur),
      scrim: _clampD(scrim, 0.25, AppearanceRanges.wallpaperScrim),
      scale: _clampD(scale, 1, AppearanceRanges.wallpaperScale),
      offsetX: _clampD(offsetX, 0, AppearanceRanges.wallpaperOffset),
      offsetY: _clampD(offsetY, 0, AppearanceRanges.wallpaperOffset),
    );
  }

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    if (builtinId != null) 'builtinId': builtinId,
    if (path != null) 'path': path,
    'brightness': brightness,
    'blur': blur,
    'scrim': scrim,
    'scale': scale,
    'offsetX': offsetX,
    'offsetY': offsetY,
  };

  factory WallpaperConfig.fromJson(Object? json) {
    final m = _asMap(json);
    if (m.isEmpty) return WallpaperConfig.none;
    return WallpaperConfig(
      kind: _enumByName(WallpaperKind.values, m['kind'], WallpaperKind.none),
      builtinId: m['builtinId'] as String?,
      path: m['path'] as String?,
      brightness: _clampD(
        m['brightness'],
        0,
        AppearanceRanges.wallpaperBrightness,
      ),
      blur: _clampD(m['blur'], 0, AppearanceRanges.wallpaperBlur),
      scrim: _clampD(m['scrim'], 0.25, AppearanceRanges.wallpaperScrim),
      scale: _clampD(m['scale'], 1, AppearanceRanges.wallpaperScale),
      offsetX: _clampD(m['offsetX'], 0, AppearanceRanges.wallpaperOffset),
      offsetY: _clampD(m['offsetY'], 0, AppearanceRanges.wallpaperOffset),
    ).sanitized();
  }

  @override
  bool operator ==(Object other) =>
      other is WallpaperConfig &&
      other.kind == kind &&
      other.builtinId == builtinId &&
      other.path == path &&
      other.brightness == brightness &&
      other.blur == blur &&
      other.scrim == scrim &&
      other.scale == scale &&
      other.offsetX == offsetX &&
      other.offsetY == offsetY;

  @override
  int get hashCode => Object.hash(
    kind,
    builtinId,
    path,
    brightness,
    blur,
    scrim,
    scale,
    offsetX,
    offsetY,
  );
}

// ---------------------------------------------------------------------------
// 外观配置
// ---------------------------------------------------------------------------

class AppearanceConfig {
  const AppearanceConfig({
    this.version = currentVersion,
    this.themeMode = AppThemeMode.oled,
    this.brandColor,
    this.useDynamicColor = false,
    this.useWallpaperColor = false,
    this.wallpaperLight = WallpaperConfig.none,
    this.wallpaperDark = WallpaperConfig.none,
    this.wallpaperSeedLight,
    this.wallpaperSeedDark,
    this.glassTier = GlassTier.standard,
    this.glassOpacity = 0.52,
    this.refraction = 60,
    this.blur = 2.5,
    this.thickness = 20,
    this.rimHighlight = 0.42,
    this.dispersion = 0,
    this.tintColor,
    this.shadowStrength = 1,
    this.cornerRadius = 24,
    this.springStrength = 0.5,
    this.navStyle = NavStyle.floating,
    this.navIconOnly = false,
    this.navWidthFactor = 0.94,
    this.navHeight = 64,
    this.navMargin = 16,
    this.fontEn = FontChoice.system,
    this.fontZh = FontChoice.system,
    this.fontWord = FontChoice.system,
    this.fontScale = 1,
    this.lineHeight = 1.5,
    this.definitionSpacing = 8,
    this.density = UiDensity.standard,
    this.detailBackground = DetailBackground.follow,
    this.detailBackgroundColor,
    this.reduceMotion = ReduceMotion.system,
    this.animationSpeed = 1.0,
    this.autoDowngrade = true,
  });

  static const currentVersion = 2;

  final int version;
  final AppThemeMode themeMode;

  /// 自定义主题色（ARGB int），null = 用默认/动态/壁纸取色。
  final int? brandColor;

  /// Android 系统动态取色（dynamic_color）；设备不支持时自动回退。
  final bool useDynamicColor;

  /// 从当前壁纸提取主色作为主题色。
  final bool useWallpaperColor;

  final WallpaperConfig wallpaperLight;
  final WallpaperConfig wallpaperDark;

  /// 壁纸图片提取出的主色缓存（选图时由 Provider 写入，
  /// 避免每次构建主题都解码图片）。
  final int? wallpaperSeedLight;
  final int? wallpaperSeedDark;

  final GlassTier glassTier;

  // 高级玻璃参数（custom 档生效；默认值与 standard 档一致，切换不跳变）。
  /// 玻璃不透明度 -> LiquidGlassStyle.tint 的 alpha。
  final double glassOpacity;

  /// 折射强度 -> refraction。
  final double refraction;

  /// 玻璃模糊 -> blur。
  final double blur;

  /// 厚度感 -> bevel。
  final double thickness;

  /// 边缘高光 -> rim。
  final double rimHighlight;

  /// 色散 -> dispersion。
  final double dispersion;

  /// 玻璃染色（ARGB int），null = 跟随表面色。
  final int? tintColor;

  /// 阴影强度倍率（GlassSurface 阴影 alpha/模糊）。
  final double shadowStrength;

  /// 默认圆角（玻璃表面未指定半径时 + 主题卡片/弹窗/输入框形状）。
  final double cornerRadius;

  /// 弹簧强度 0..1（按压回弹动画的时长/曲线）。
  final double springStrength;

  final NavStyle navStyle;
  final bool navIconOnly;

  /// 导航宽度占屏宽比例（悬浮 Dock 用，B 部分布局消费）。
  final double navWidthFactor;
  final double navHeight;
  final double navMargin;

  final FontChoice fontEn;
  final FontChoice fontZh;
  final FontChoice fontWord;

  /// 全局字号缩放（MediaQuery textScaler 倍率）。
  final double fontScale;

  /// 正文行高（主题文本样式按 lineHeight/1.5 缩放）。
  final double lineHeight;

  /// 详情页释义条目间距（B 部分详情页消费）。
  final double definitionSpacing;

  final UiDensity density;
  final DetailBackground detailBackground;

  /// detailBackground == solid 时的纯色（ARGB int），null = 用表面色。
  final int? detailBackgroundColor;

  final ReduceMotion reduceMotion;

  /// 动画速度倍率 0.5..2（页面/面板过渡时长按此缩放）。
  final double animationSpeed;

  /// 掉帧时自动降玻璃档位（会话内降级，不改持久化配置）。
  final bool autoDowngrade;

  static const defaults = AppearanceConfig();

  WallpaperConfig wallpaperFor({required bool dark}) =>
      dark ? wallpaperDark : wallpaperLight;

  int? wallpaperSeedFor({required bool dark}) {
    final w = wallpaperFor(dark: dark);
    if (w.kind == WallpaperKind.builtin) {
      final b = BuiltinWallpapers.byId(w.builtinId);
      return dark ? b?.dominantDark : b?.dominantLight;
    }
    return dark ? wallpaperSeedDark : wallpaperSeedLight;
  }

  AppearanceConfig copyWith({
    AppThemeMode? themeMode,
    Object? brandColor = _unset,
    bool? useDynamicColor,
    bool? useWallpaperColor,
    WallpaperConfig? wallpaperLight,
    WallpaperConfig? wallpaperDark,
    Object? wallpaperSeedLight = _unset,
    Object? wallpaperSeedDark = _unset,
    GlassTier? glassTier,
    double? glassOpacity,
    double? refraction,
    double? blur,
    double? thickness,
    double? rimHighlight,
    double? dispersion,
    Object? tintColor = _unset,
    double? shadowStrength,
    double? cornerRadius,
    double? springStrength,
    NavStyle? navStyle,
    bool? navIconOnly,
    double? navWidthFactor,
    double? navHeight,
    double? navMargin,
    FontChoice? fontEn,
    FontChoice? fontZh,
    FontChoice? fontWord,
    double? fontScale,
    double? lineHeight,
    double? definitionSpacing,
    UiDensity? density,
    DetailBackground? detailBackground,
    Object? detailBackgroundColor = _unset,
    ReduceMotion? reduceMotion,
    double? animationSpeed,
    bool? autoDowngrade,
  }) {
    return AppearanceConfig(
      version: currentVersion,
      themeMode: themeMode ?? this.themeMode,
      brandColor: identical(brandColor, _unset)
          ? this.brandColor
          : brandColor as int?,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      useWallpaperColor: useWallpaperColor ?? this.useWallpaperColor,
      wallpaperLight: wallpaperLight ?? this.wallpaperLight,
      wallpaperDark: wallpaperDark ?? this.wallpaperDark,
      wallpaperSeedLight: identical(wallpaperSeedLight, _unset)
          ? this.wallpaperSeedLight
          : wallpaperSeedLight as int?,
      wallpaperSeedDark: identical(wallpaperSeedDark, _unset)
          ? this.wallpaperSeedDark
          : wallpaperSeedDark as int?,
      glassTier: glassTier ?? this.glassTier,
      glassOpacity: glassOpacity ?? this.glassOpacity,
      refraction: refraction ?? this.refraction,
      blur: blur ?? this.blur,
      thickness: thickness ?? this.thickness,
      rimHighlight: rimHighlight ?? this.rimHighlight,
      dispersion: dispersion ?? this.dispersion,
      tintColor: identical(tintColor, _unset)
          ? this.tintColor
          : tintColor as int?,
      shadowStrength: shadowStrength ?? this.shadowStrength,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      springStrength: springStrength ?? this.springStrength,
      navStyle: navStyle ?? this.navStyle,
      navIconOnly: navIconOnly ?? this.navIconOnly,
      navWidthFactor: navWidthFactor ?? this.navWidthFactor,
      navHeight: navHeight ?? this.navHeight,
      navMargin: navMargin ?? this.navMargin,
      fontEn: fontEn ?? this.fontEn,
      fontZh: fontZh ?? this.fontZh,
      fontWord: fontWord ?? this.fontWord,
      fontScale: fontScale ?? this.fontScale,
      lineHeight: lineHeight ?? this.lineHeight,
      definitionSpacing: definitionSpacing ?? this.definitionSpacing,
      density: density ?? this.density,
      detailBackground: detailBackground ?? this.detailBackground,
      detailBackgroundColor: identical(detailBackgroundColor, _unset)
          ? this.detailBackgroundColor
          : detailBackgroundColor as int?,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      animationSpeed: animationSpeed ?? this.animationSpeed,
      autoDowngrade: autoDowngrade ?? this.autoDowngrade,
    ).sanitized();
  }

  /// 全部数值 clamp 到合法范围；非法值回退默认。
  AppearanceConfig sanitized() {
    const d = defaults;
    return AppearanceConfig(
      version: currentVersion,
      themeMode: themeMode,
      brandColor: brandColor == null ? null : brandColor! & 0xFFFFFFFF,
      useDynamicColor: useDynamicColor,
      useWallpaperColor: useWallpaperColor,
      wallpaperLight: wallpaperLight.sanitized(),
      wallpaperDark: wallpaperDark.sanitized(),
      wallpaperSeedLight: wallpaperSeedLight == null
          ? null
          : wallpaperSeedLight! & 0xFFFFFFFF,
      wallpaperSeedDark: wallpaperSeedDark == null
          ? null
          : wallpaperSeedDark! & 0xFFFFFFFF,
      glassTier: glassTier,
      glassOpacity: _clampD(
        glassOpacity,
        d.glassOpacity,
        AppearanceRanges.glassOpacity,
      ),
      refraction: _clampD(
        refraction,
        d.refraction,
        AppearanceRanges.refraction,
      ),
      blur: _clampD(blur, d.blur, AppearanceRanges.blur),
      thickness: _clampD(thickness, d.thickness, AppearanceRanges.thickness),
      rimHighlight: _clampD(
        rimHighlight,
        d.rimHighlight,
        AppearanceRanges.rimHighlight,
      ),
      dispersion: _clampD(
        dispersion,
        d.dispersion,
        AppearanceRanges.dispersion,
      ),
      tintColor: tintColor == null ? null : tintColor! & 0xFFFFFFFF,
      shadowStrength: _clampD(
        shadowStrength,
        d.shadowStrength,
        AppearanceRanges.shadowStrength,
      ),
      cornerRadius: _clampD(
        cornerRadius,
        d.cornerRadius,
        AppearanceRanges.cornerRadius,
      ),
      springStrength: _clampD(
        springStrength,
        d.springStrength,
        AppearanceRanges.springStrength,
      ),
      navStyle: navStyle,
      navIconOnly: navIconOnly,
      navWidthFactor: _clampD(
        navWidthFactor,
        d.navWidthFactor,
        AppearanceRanges.navWidthFactor,
      ),
      navHeight: _clampD(navHeight, d.navHeight, AppearanceRanges.navHeight),
      navMargin: _clampD(navMargin, d.navMargin, AppearanceRanges.navMargin),
      fontEn: fontEn,
      fontZh: fontZh,
      fontWord: fontWord,
      fontScale: _clampD(fontScale, d.fontScale, AppearanceRanges.fontScale),
      lineHeight: _clampD(
        lineHeight,
        d.lineHeight,
        AppearanceRanges.lineHeight,
      ),
      definitionSpacing: _clampD(
        definitionSpacing,
        d.definitionSpacing,
        AppearanceRanges.definitionSpacing,
      ),
      density: density,
      detailBackground: detailBackground,
      detailBackgroundColor: detailBackgroundColor == null
          ? null
          : detailBackgroundColor! & 0xFFFFFFFF,
      reduceMotion: reduceMotion,
      animationSpeed: animationSpeed.clamp(0.5, 2.0).toDouble(),
      autoDowngrade: autoDowngrade,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'themeMode': themeMode.name,
    if (brandColor != null) 'brandColor': brandColor,
    'useDynamicColor': useDynamicColor,
    'useWallpaperColor': useWallpaperColor,
    'wallpaperLight': wallpaperLight.toJson(),
    'wallpaperDark': wallpaperDark.toJson(),
    if (wallpaperSeedLight != null) 'wallpaperSeedLight': wallpaperSeedLight,
    if (wallpaperSeedDark != null) 'wallpaperSeedDark': wallpaperSeedDark,
    'glassTier': glassTier.name,
    'glassOpacity': glassOpacity,
    'refraction': refraction,
    'blur': blur,
    'thickness': thickness,
    'rimHighlight': rimHighlight,
    'dispersion': dispersion,
    if (tintColor != null) 'tintColor': tintColor,
    'shadowStrength': shadowStrength,
    'cornerRadius': cornerRadius,
    'springStrength': springStrength,
    'navStyle': navStyle.name,
    'navIconOnly': navIconOnly,
    'navWidthFactor': navWidthFactor,
    'navHeight': navHeight,
    'navMargin': navMargin,
    'fontEn': fontEn.name,
    'fontZh': fontZh.name,
    'fontWord': fontWord.name,
    'fontScale': fontScale,
    'lineHeight': lineHeight,
    'definitionSpacing': definitionSpacing,
    'density': density.name,
    'detailBackground': detailBackground.name,
    if (detailBackgroundColor != null)
      'detailBackgroundColor': detailBackgroundColor,
    'reduceMotion': reduceMotion.name,
    'animationSpeed': animationSpeed,
    'autoDowngrade': autoDowngrade,
  };

  /// 容错解析 + 迁移：
  /// - 缺字段/类型错误/非法枚举 -> 默认值；
  /// - 数值超范围 -> clamp；
  /// - v0 旧键：glassQuality(0/1/2)、darkMode(bool)、brand(色值)。
  factory AppearanceConfig.fromJson(Object? json) {
    final m = _asMap(json);
    const d = defaults;
    if (m.isEmpty) return d;

    var themeMode = _enumByName(
      AppThemeMode.values,
      m['themeMode'],
      d.themeMode,
    );
    if (!m.containsKey('themeMode') && m['darkMode'] is bool) {
      themeMode = (m['darkMode'] as bool)
          ? AppThemeMode.dark
          : AppThemeMode.light;
    }
    var glassTier = _enumByName(GlassTier.values, m['glassTier'], d.glassTier);
    if (!m.containsKey('glassTier') && m['glassQuality'] is num) {
      glassTier = switch ((m['glassQuality'] as num).toInt().clamp(0, 2)) {
        0 => GlassTier.off,
        2 => GlassTier.high,
        _ => GlassTier.standard,
      };
    }

    return AppearanceConfig(
      version: currentVersion,
      themeMode: themeMode,
      brandColor: _asColor(m['brandColor'] ?? m['brand']),
      useDynamicColor: _asBool(m['useDynamicColor'], d.useDynamicColor),
      useWallpaperColor: _asBool(m['useWallpaperColor'], d.useWallpaperColor),
      wallpaperLight: WallpaperConfig.fromJson(m['wallpaperLight']),
      wallpaperDark: WallpaperConfig.fromJson(m['wallpaperDark']),
      wallpaperSeedLight: _asColor(m['wallpaperSeedLight']),
      wallpaperSeedDark: _asColor(m['wallpaperSeedDark']),
      glassTier: glassTier,
      glassOpacity: _clampD(
        m['glassOpacity'],
        d.glassOpacity,
        AppearanceRanges.glassOpacity,
      ),
      refraction: _clampD(
        m['refraction'],
        d.refraction,
        AppearanceRanges.refraction,
      ),
      blur: _clampD(m['blur'], d.blur, AppearanceRanges.blur),
      thickness: _clampD(
        m['thickness'],
        d.thickness,
        AppearanceRanges.thickness,
      ),
      rimHighlight: _clampD(
        m['rimHighlight'],
        d.rimHighlight,
        AppearanceRanges.rimHighlight,
      ),
      dispersion: _clampD(
        m['dispersion'],
        d.dispersion,
        AppearanceRanges.dispersion,
      ),
      tintColor: _asColor(m['tintColor']),
      shadowStrength: _clampD(
        m['shadowStrength'],
        d.shadowStrength,
        AppearanceRanges.shadowStrength,
      ),
      cornerRadius: _clampD(
        m['cornerRadius'],
        d.cornerRadius,
        AppearanceRanges.cornerRadius,
      ),
      springStrength: _clampD(
        m['springStrength'],
        d.springStrength,
        AppearanceRanges.springStrength,
      ),
      navStyle: _enumByName(NavStyle.values, m['navStyle'], d.navStyle),
      navIconOnly: _asBool(m['navIconOnly'], d.navIconOnly),
      navWidthFactor: _clampD(
        m['navWidthFactor'],
        d.navWidthFactor,
        AppearanceRanges.navWidthFactor,
      ),
      navHeight: _clampD(
        m['navHeight'],
        d.navHeight,
        AppearanceRanges.navHeight,
      ),
      navMargin: _clampD(
        m['navMargin'],
        d.navMargin,
        AppearanceRanges.navMargin,
      ),
      fontEn: _enumByName(FontChoice.values, m['fontEn'], d.fontEn),
      fontZh: _enumByName(FontChoice.values, m['fontZh'], d.fontZh),
      fontWord: _enumByName(FontChoice.values, m['fontWord'], d.fontWord),
      fontScale: _clampD(
        m['fontScale'],
        d.fontScale,
        AppearanceRanges.fontScale,
      ),
      lineHeight: _clampD(
        m['lineHeight'],
        d.lineHeight,
        AppearanceRanges.lineHeight,
      ),
      definitionSpacing: _clampD(
        m['definitionSpacing'],
        d.definitionSpacing,
        AppearanceRanges.definitionSpacing,
      ),
      density: _enumByName(UiDensity.values, m['density'], d.density),
      detailBackground: _enumByName(
        DetailBackground.values,
        m['detailBackground'],
        d.detailBackground,
      ),
      detailBackgroundColor: _asColor(m['detailBackgroundColor']),
      reduceMotion: _enumByName(
        ReduceMotion.values,
        m['reduceMotion'],
        d.reduceMotion,
      ),
      animationSpeed: _clampD(m['animationSpeed'], d.animationSpeed, (min: 0.5, max: 2.0)),
      autoDowngrade: _asBool(m['autoDowngrade'], d.autoDowngrade),
    ).sanitized();
  }

  /// 四套预设的外观部分（完整主题包见 AppearancePresets）。
  factory AppearanceConfig.preset(HomePreset preset) =>
      AppearancePresets.packageFor(preset).config;

  @override
  bool operator ==(Object other) =>
      other is AppearanceConfig &&
      other.themeMode == themeMode &&
      other.brandColor == brandColor &&
      other.useDynamicColor == useDynamicColor &&
      other.useWallpaperColor == useWallpaperColor &&
      other.wallpaperLight == wallpaperLight &&
      other.wallpaperDark == wallpaperDark &&
      other.wallpaperSeedLight == wallpaperSeedLight &&
      other.wallpaperSeedDark == wallpaperSeedDark &&
      other.glassTier == glassTier &&
      other.glassOpacity == glassOpacity &&
      other.refraction == refraction &&
      other.blur == blur &&
      other.thickness == thickness &&
      other.rimHighlight == rimHighlight &&
      other.dispersion == dispersion &&
      other.tintColor == tintColor &&
      other.shadowStrength == shadowStrength &&
      other.cornerRadius == cornerRadius &&
      other.springStrength == springStrength &&
      other.navStyle == navStyle &&
      other.navIconOnly == navIconOnly &&
      other.navWidthFactor == navWidthFactor &&
      other.navHeight == navHeight &&
      other.navMargin == navMargin &&
      other.fontEn == fontEn &&
      other.fontZh == fontZh &&
      other.fontWord == fontWord &&
      other.fontScale == fontScale &&
      other.lineHeight == lineHeight &&
      other.definitionSpacing == definitionSpacing &&
      other.density == density &&
      other.detailBackground == detailBackground &&
      other.detailBackgroundColor == detailBackgroundColor &&
      other.reduceMotion == reduceMotion &&
      other.animationSpeed == animationSpeed &&
      other.autoDowngrade == autoDowngrade;

  @override
  int get hashCode => Object.hashAll([
    themeMode,
    brandColor,
    useDynamicColor,
    useWallpaperColor,
    wallpaperLight,
    wallpaperDark,
    wallpaperSeedLight,
    wallpaperSeedDark,
    glassTier,
    glassOpacity,
    refraction,
    blur,
    thickness,
    rimHighlight,
    dispersion,
    tintColor,
    shadowStrength,
    cornerRadius,
    springStrength,
    navStyle,
    navIconOnly,
    navWidthFactor,
    navHeight,
    navMargin,
    fontEn,
    fontZh,
    fontWord,
    fontScale,
    lineHeight,
    definitionSpacing,
    density,
    detailBackground,
    detailBackgroundColor,
    reduceMotion,
    animationSpeed,
    autoDowngrade,
  ]);
}

// ---------------------------------------------------------------------------
// 首页布局配置
// ---------------------------------------------------------------------------

class HomeModuleConfig {
  const HomeModuleConfig({required this.id, this.visible = true});

  final HomeModuleId id;
  final bool visible;

  HomeModuleConfig copyWith({bool? visible}) =>
      HomeModuleConfig(id: id, visible: visible ?? this.visible);

  Map<String, dynamic> toJson() => {'id': id.name, 'visible': visible};

  @override
  bool operator ==(Object other) =>
      other is HomeModuleConfig && other.id == id && other.visible == visible;

  @override
  int get hashCode => Object.hash(id, visible);
}

class HomeLayoutConfig {
  const HomeLayoutConfig({
    this.version = currentVersion,
    this.preset = HomePreset.classic,
    this.modules = defaultModules,
    this.quickActions = defaultQuickActions,
    this.dailyWordSize = DailyWordSize.medium,
    this.recentCount = 8,
    this.welcomeText = '想查什么？',
    this.defaultTab = 0,
    this.density = UiDensity.standard,
  });

  static const currentVersion = 2;

  /// 简洁首页：问候短句 + 输入框 + 最多四个快捷入口 + 折叠最近查询。
  /// welcome/prompts/dailyWord/progress 为旧配置兼容 id，强制隐藏。
  static const defaultModules = [
    HomeModuleConfig(id: HomeModuleId.welcome, visible: false),
    HomeModuleConfig(id: HomeModuleId.prompts, visible: false),
    HomeModuleConfig(id: HomeModuleId.quickActions, visible: false),
    HomeModuleConfig(id: HomeModuleId.dailyWord, visible: false),
    HomeModuleConfig(id: HomeModuleId.recent),
    HomeModuleConfig(id: HomeModuleId.progress, visible: false),
  ];

  static const defaultQuickActions = [
    QuickActionIds.translate,
    QuickActionIds.randomWord,
    QuickActionIds.learn,
    QuickActionIds.favorites,
  ];

  final int version;
  final HomePreset preset;

  /// 有序模块列表；sanitized 后保证每个模块恰好出现一次。
  final List<HomeModuleConfig> modules;

  /// 有序快捷入口 id 列表（见 QuickActionIds）。
  final List<String> quickActions;

  final DailyWordSize dailyWordSize;
  final int recentCount;
  final String welcomeText;

  /// 启动默认 tab：0 查词 / 1 生词本 / 2 历史。
  final int defaultTab;

  /// 与 AppearanceConfig.density 同步（Provider 负责双向同步）。
  final UiDensity density;

  static const defaults = HomeLayoutConfig();

  List<HomeModuleConfig> get visibleModules =>
      modules.where((m) => m.visible).toList();

  bool isVisible(HomeModuleId id) =>
      modules.any((m) => m.id == id && m.visible);

  HomeLayoutConfig copyWith({
    HomePreset? preset,
    List<HomeModuleConfig>? modules,
    List<String>? quickActions,
    DailyWordSize? dailyWordSize,
    int? recentCount,
    String? welcomeText,
    int? defaultTab,
    UiDensity? density,
  }) {
    return HomeLayoutConfig(
      version: currentVersion,
      preset: preset ?? this.preset,
      modules: modules ?? this.modules,
      quickActions: quickActions ?? this.quickActions,
      dailyWordSize: dailyWordSize ?? this.dailyWordSize,
      recentCount: recentCount ?? this.recentCount,
      welcomeText: welcomeText ?? this.welcomeText,
      defaultTab: defaultTab ?? this.defaultTab,
      density: density ?? this.density,
    ).sanitized();
  }

  HomeLayoutConfig sanitized() {
    // 模块：去重、丢未知（枚举层已保证）、缺失的按默认顺序补到末尾。
    final seen = <HomeModuleId>{};
    final mods = <HomeModuleConfig>[];
    for (final m in modules) {
      // 已下线模块（提示词/每日一词/学习进度/欢迎卡）强制隐藏，
      // 保留 id 兼容旧数据，迁移不报错、界面无入口。
      const removed = {
        HomeModuleId.prompts,
        HomeModuleId.dailyWord,
        HomeModuleId.progress,
        HomeModuleId.welcome,
      };
      if (seen.add(m.id)) {
        mods.add(removed.contains(m.id) ? m.copyWith(visible: false) : m);
      }
    }
    for (final d in defaultModules) {
      if (seen.add(d.id)) mods.add(d);
    }
    // 快捷入口：只保留已知 id、去重、最多四个；空列表回退默认。
    final qaSeen = <String>{};
    final qa = <String>[];
    for (final id in quickActions) {
      // 旧配置的 AI 快捷入口直接丢弃，不在界面留占位。
      if (id == QuickActionIds.aiChat ||
          id == QuickActionIds.prompts ||
          id == QuickActionIds.dailyWord) {
        continue;
      }
      if (QuickActionIds.all.contains(id) && qaSeen.add(id)) qa.add(id);
      if (qa.length >= 4) break;
    }
    final welcome = welcomeText.trim();
    return HomeLayoutConfig(
      version: currentVersion,
      // 旧 AI 预设迁移为经典预设。
      preset: preset == HomePreset.ai ? HomePreset.classic : preset,
      modules: List.unmodifiable(mods),
      quickActions: List.unmodifiable(qa.isEmpty ? defaultQuickActions : qa),
      dailyWordSize: dailyWordSize,
      recentCount: _clampI(
        recentCount,
        defaults.recentCount,
        AppearanceRanges.recentCount,
      ),
      welcomeText: welcome.isEmpty
          ? defaults.welcomeText
          : (welcome.length > 60 ? welcome.substring(0, 60) : welcome),
      defaultTab: _clampI(defaultTab, 0, AppearanceRanges.defaultTab),
      density: density,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'preset': preset.name,
    'modules': [for (final m in modules) m.toJson()],
    'quickActions': quickActions,
    'dailyWordSize': dailyWordSize.name,
    'recentCount': recentCount,
    'welcomeText': welcomeText,
    'defaultTab': defaultTab,
    'density': density.name,
  };

  factory HomeLayoutConfig.fromJson(Object? json) {
    final m = _asMap(json);
    const d = defaults;
    if (m.isEmpty) return d;
    final mods = <HomeModuleConfig>[];
    if (m['modules'] is List) {
      for (final e in m['modules'] as List) {
        final em = _asMap(e);
        final id = _enumByName(
          HomeModuleId.values,
          em['id'],
          HomeModuleId.welcome,
        );
        // 未知 id 字符串直接丢弃，不误映射到 welcome。
        if (em['id'] is String &&
            !HomeModuleId.values.any((v) => v.name == em['id'])) {
          continue;
        }
        // v1->v2 极简迁移：快捷入口默认隐藏（实验室可调回）。
        final oldVersion = (m['version'] as num?)?.toInt() ?? 1;
        mods.add(
          HomeModuleConfig(
            id: id,
            visible:
                _asBool(em['visible'], true) &&
                !(oldVersion < 2 && id == HomeModuleId.quickActions),
          ),
        );
      }
    }
    final qa = <String>[];
    if (m['quickActions'] is List) {
      for (final e in m['quickActions'] as List) {
        if (e is String) qa.add(e);
      }
    }
    return HomeLayoutConfig(
      version: currentVersion,
      preset: _enumByName(HomePreset.values, m['preset'], d.preset),
      modules: mods.isEmpty ? defaultModules : mods,
      quickActions: qa.isEmpty ? defaultQuickActions : qa,
      dailyWordSize: _enumByName(
        DailyWordSize.values,
        m['dailyWordSize'],
        d.dailyWordSize,
      ),
      recentCount: _clampI(
        m['recentCount'],
        d.recentCount,
        AppearanceRanges.recentCount,
      ),
      welcomeText: m['welcomeText'] is String
          ? m['welcomeText'] as String
          : d.welcomeText,
      defaultTab: _clampI(m['defaultTab'], 0, AppearanceRanges.defaultTab),
      density: _enumByName(UiDensity.values, m['density'], d.density),
    ).sanitized();
  }

  factory HomeLayoutConfig.preset(HomePreset preset) =>
      AppearancePresets.packageFor(preset).homeLayout;

  @override
  bool operator ==(Object other) =>
      other is HomeLayoutConfig &&
      other.preset == preset &&
      _listEquals(other.modules, modules) &&
      _listEquals(other.quickActions, quickActions) &&
      other.dailyWordSize == dailyWordSize &&
      other.recentCount == recentCount &&
      other.welcomeText == welcomeText &&
      other.defaultTab == defaultTab &&
      other.density == density;

  @override
  int get hashCode => Object.hash(
    preset,
    Object.hashAll(modules),
    Object.hashAll(quickActions),
    dailyWordSize,
    recentCount,
    welcomeText,
    defaultTab,
    density,
  );
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

// ---------------------------------------------------------------------------
// 主题包（可分享，不含任何用户数据）
// ---------------------------------------------------------------------------

class ThemePackage {
  const ThemePackage({
    required this.name,
    this.author = '',
    this.description = '',
    this.version = currentVersion,
    required this.config,
    required this.homeLayout,
  });

  static const currentVersion = 2;

  final String name;
  final String author;
  final String description;

  /// 主题包格式版本（与 config.version 独立）。
  final int version;
  final AppearanceConfig config;
  final HomeLayoutConfig homeLayout;

  /// 导出用 JSON：剥离本地壁纸图片路径（隐私 + 不可移植），
  /// 内置壁纸保留；不含生词/历史/API Key 等任何用户数据。
  Map<String, dynamic> toJson() {
    final c = config.copyWith(
      wallpaperLight: _exportWallpaper(config.wallpaperLight),
      wallpaperDark: _exportWallpaper(config.wallpaperDark),
      wallpaperSeedLight: null,
      wallpaperSeedDark: null,
    );
    return {
      'name': name,
      'author': author,
      'description': description,
      'version': version,
      'config': c.toJson(),
      'homeLayout': homeLayout.toJson(),
    };
  }

  static WallpaperConfig _exportWallpaper(WallpaperConfig w) =>
      w.kind == WallpaperKind.image
      ? w.copyWith(kind: WallpaperKind.none, path: null)
      : w.copyWith(path: null);

  /// 校验主题包 JSON，返回错误列表（空 = 可导入）。
  /// 拒绝：含个人信息/密钥字段（任意嵌套层级）、版本超出支持范围、
  /// 名称为空、config/homeLayout 缺失。
  static List<String> validateJson(Object? json) {
    final errors = <String>[];
    if (json is! Map) return ['主题包不是 JSON 对象'];
    final m = _asMap(json);
    _scanForbidden(m, '', errors);
    final name = m['name'];
    if (name is! String || name.trim().isEmpty) errors.add('缺少主题名称');
    if (name is String && name.length > 60) errors.add('主题名称过长');
    final v = m['version'];
    if (v is num && (v.toInt() < 1 || v.toInt() > currentVersion)) {
      errors.add('主题包版本 ${v.toInt()} 不受支持（支持 1..$currentVersion）');
    }
    if (m['config'] is! Map) errors.add('缺少 config');
    if (m['homeLayout'] is! Map) errors.add('缺少 homeLayout');
    return errors;
  }

  static const _forbiddenKeyParts = [
    'apikey',
    'api_key',
    'password',
    'passwd',
    'token',
    'secret',
    'credential',
    'favorites',
    'favourite',
    'history',
    'conversation',
    'aiconfig',
    'prompts',
    'preferuk',
    'backup',
  ];

  static void _scanForbidden(Object? node, String path, List<String> errors) {
    if (node is Map) {
      for (final entry in node.entries) {
        final key = '${entry.key}';
        final normalized = key.toLowerCase().replaceAll('-', '_');
        if (_forbiddenKeyParts.any(normalized.contains)) {
          errors.add('含不允许的个人信息字段：${path.isEmpty ? key : '$path.$key'}');
        }
        _scanForbidden(entry.value, path.isEmpty ? key : '$path.$key', errors);
      }
    } else if (node is List) {
      for (var i = 0; i < node.length; i++) {
        _scanForbidden(node[i], '$path[$i]', errors);
      }
    }
  }

  /// 解析并校验；非法时抛 FormatException（消息为全部错误拼接）。
  /// 参数范围在此 clamp，本地图片壁纸路径被剥离。
  factory ThemePackage.fromJson(Object? json) {
    final errors = validateJson(json);
    if (errors.isNotEmpty) {
      throw FormatException('主题包校验失败：${errors.join('；')}');
    }
    final m = _asMap(json);
    final config = AppearanceConfig.fromJson(m['config']);
    return ThemePackage(
      name: (m['name'] as String).trim(),
      author: _truncate(m['author'] as String? ?? '', 60),
      description: _truncate(m['description'] as String? ?? '', 300),
      version: currentVersion,
      config: config.copyWith(
        wallpaperLight: _exportWallpaper(config.wallpaperLight),
        wallpaperDark: _exportWallpaper(config.wallpaperDark),
        wallpaperSeedLight: null,
        wallpaperSeedDark: null,
      ),
      homeLayout: HomeLayoutConfig.fromJson(m['homeLayout']),
    );
  }

  static ThemePackage? tryParse(Object? json) {
    try {
      return ThemePackage.fromJson(json);
    } on FormatException {
      return null;
    }
  }

  static String _truncate(String s, int max) =>
      s.length > max ? s.substring(0, max) : s;

  ThemePackage copyWith({
    String? name,
    String? author,
    String? description,
    AppearanceConfig? config,
    HomeLayoutConfig? homeLayout,
  }) {
    return ThemePackage(
      name: name ?? this.name,
      author: author ?? this.author,
      description: description ?? this.description,
      version: version,
      config: config ?? this.config,
      homeLayout: homeLayout ?? this.homeLayout,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThemePackage &&
      other.name == name &&
      other.author == author &&
      other.description == description &&
      other.config == config &&
      other.homeLayout == homeLayout;

  @override
  int get hashCode =>
      Object.hash(name, author, description, config, homeLayout);
}

// ---------------------------------------------------------------------------
// 四套预设（应用 = 返回完整 ThemePackage）
// ---------------------------------------------------------------------------

abstract final class AppearancePresets {
  /// 基础验收版三套预设；旧 AI 预设 id 迁移为经典（兼容已保存配置）。
  static ThemePackage packageFor(HomePreset preset) => switch (preset) {
    HomePreset.classic || HomePreset.ai => classic(),
    HomePreset.wallpaperGlass => wallpaperGlass(),
    HomePreset.paper => paper(),
    HomePreset.minimal => minimal(),
    HomePreset.study => study(),
  };

  static List<ThemePackage> get all =>
      [minimal(), classic(), study(), wallpaperGlass(), paper()];

  /// 极简：问候+输入为中心，模块最少，舒适密度。
  static ThemePackage minimal() {
    return const ThemePackage(
      name: '极简',
      author: 'Lexisle',
      description: '问候与输入为中心，快捷入口四个，模块最少。',
      config: AppearanceConfig(
        themeMode: AppThemeMode.oled,
        glassTier: GlassTier.standard,
        navStyle: NavStyle.floating,
        navWidthFactor: 0.86,
        navHeight: 60,
        density: UiDensity.comfortable,
        cornerRadius: 24,
      ),
      homeLayout: HomeLayoutConfig(
        preset: HomePreset.minimal,
        density: UiDensity.comfortable,
        modules: [
          HomeModuleConfig(id: HomeModuleId.welcome, visible: false),
          HomeModuleConfig(id: HomeModuleId.quickActions, visible: false),
          HomeModuleConfig(id: HomeModuleId.dailyWord, visible: false),
          HomeModuleConfig(id: HomeModuleId.recent, visible: false),
          HomeModuleConfig(id: HomeModuleId.prompts, visible: false),
          HomeModuleConfig(id: HomeModuleId.progress, visible: false),
        ],
        recentCount: 3,
      ),
    );
  }

  /// 学习：快捷入口+最近查询优先，紧凑密度。
  static ThemePackage study() {
    return const ThemePackage(
      name: '学习',
      author: 'Lexisle',
      description: '快捷入口与最近查询优先的学习布局。',
      config: AppearanceConfig(
        themeMode: AppThemeMode.oled,
        glassTier: GlassTier.standard,
        navStyle: NavStyle.floating,
        navWidthFactor: 0.86,
        navHeight: 60,
        density: UiDensity.compact,
        cornerRadius: 16,
      ),
      homeLayout: HomeLayoutConfig(
        preset: HomePreset.study,
        density: UiDensity.compact,
        modules: [
          HomeModuleConfig(id: HomeModuleId.dailyWord, visible: false),
          HomeModuleConfig(id: HomeModuleId.quickActions, visible: false),
          HomeModuleConfig(id: HomeModuleId.recent),
          HomeModuleConfig(id: HomeModuleId.progress, visible: false),
          HomeModuleConfig(id: HomeModuleId.welcome, visible: false),
          HomeModuleConfig(id: HomeModuleId.prompts, visible: false),
        ],
        recentCount: 8,
        quickActions: [
          QuickActionIds.learn,
          QuickActionIds.randomWord,
          QuickActionIds.favorites,
          QuickActionIds.history,
        ],
      ),
    );
  }

  /// 经典：有道式路径，紧凑密度、标准玻璃、悬浮胶囊底栏、快捷入口优先。
  static ThemePackage classic() {
    return const ThemePackage(
      name: '经典词典',
      author: 'Lexisle',
      description: '紧凑排版、标准玻璃、悬浮胶囊底栏的经典词典路径。',
      config: AppearanceConfig(
        themeMode: AppThemeMode.oled,
        glassTier: GlassTier.standard,
        // 底部默认悬浮胶囊（用户实机反馈）；实底/紧凑在外观
        // 实验室「底部导航」可选择，显式选择保留不被覆盖。
        navStyle: NavStyle.floating,
        navWidthFactor: 0.86,
        navHeight: 60,
        density: UiDensity.compact,
        cornerRadius: 14,
      ),
      homeLayout: HomeLayoutConfig(
        preset: HomePreset.classic,
        density: UiDensity.compact,
        modules: [
          HomeModuleConfig(id: HomeModuleId.quickActions, visible: false),
          HomeModuleConfig(id: HomeModuleId.dailyWord, visible: false),
          HomeModuleConfig(id: HomeModuleId.recent),
          HomeModuleConfig(id: HomeModuleId.prompts, visible: false),
          HomeModuleConfig(id: HomeModuleId.welcome, visible: false),
          HomeModuleConfig(id: HomeModuleId.progress, visible: false),
        ],
        recentCount: 5,
        // 默认快捷功能最多四个（可在布局编辑增删排序）。
        quickActions: [
          QuickActionIds.translate,
          QuickActionIds.favorites,
          QuickActionIds.learn,
          QuickActionIds.randomWord,
        ],
      ),
    );
  }

  /// 壁纸玻璃：内置壁纸（深浅独立）+ 高质量玻璃 + 壁纸取色。
  static ThemePackage wallpaperGlass() {
    return const ThemePackage(
      name: '壁纸玻璃',
      author: 'Lexisle',
      description: '内置极光壁纸配极致液态玻璃，主题色随壁纸。',
      config: AppearanceConfig(
        themeMode: AppThemeMode.oled,
        glassTier: GlassTier.high,
        useWallpaperColor: true,
        wallpaperLight: WallpaperConfig(
          kind: WallpaperKind.builtin,
          builtinId: 'aurora',
          scrim: 0.3,
        ),
        wallpaperDark: WallpaperConfig(
          kind: WallpaperKind.builtin,
          builtinId: 'ink',
          scrim: 0.35,
        ),
        cornerRadius: 28,
        springStrength: 0.7,
      ),
      homeLayout: HomeLayoutConfig(
        preset: HomePreset.wallpaperGlass,
        dailyWordSize: DailyWordSize.large,
        modules: [
          HomeModuleConfig(id: HomeModuleId.welcome, visible: false),
          HomeModuleConfig(id: HomeModuleId.prompts, visible: false),
          HomeModuleConfig(id: HomeModuleId.quickActions, visible: false),
          HomeModuleConfig(id: HomeModuleId.dailyWord, visible: false),
          HomeModuleConfig(id: HomeModuleId.recent),
          HomeModuleConfig(id: HomeModuleId.progress, visible: false),
        ],
      ),
    );
  }

  /// 纸感：衬线字体、暖色背景、玻璃关闭、舒适密度与行高。
  static ThemePackage paper() {
    return const ThemePackage(
      name: '纸感阅读',
      author: 'Lexisle',
      description: '衬线字体与暖纸背景，关闭玻璃，专注阅读。',
      config: AppearanceConfig(
        themeMode: AppThemeMode.light,
        brandColor: 0xFF38648F,
        glassTier: GlassTier.off,
        wallpaperLight: WallpaperConfig(
          kind: WallpaperKind.builtin,
          builtinId: 'paperWarm',
          scrim: 0.55,
        ),
        fontEn: FontChoice.serif,
        fontZh: FontChoice.serif,
        fontWord: FontChoice.serif,
        lineHeight: 1.65,
        definitionSpacing: 12,
        density: UiDensity.comfortable,
        detailBackground: DetailBackground.solid,
        detailBackgroundColor: 0xFFFAF8F3,
        cornerRadius: 10,
        shadowStrength: 0.4,
      ),
      homeLayout: HomeLayoutConfig(
        preset: HomePreset.paper,
        density: UiDensity.comfortable,
        welcomeText: '慢慢读，查清楚。',
        modules: [
          HomeModuleConfig(id: HomeModuleId.dailyWord, visible: false),
          HomeModuleConfig(id: HomeModuleId.welcome, visible: false),
          HomeModuleConfig(id: HomeModuleId.recent),
          HomeModuleConfig(id: HomeModuleId.quickActions, visible: false),
          HomeModuleConfig(id: HomeModuleId.prompts, visible: false),
          HomeModuleConfig(id: HomeModuleId.progress, visible: false),
        ],
        dailyWordSize: DailyWordSize.large,
        recentCount: 5,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 玻璃档位 -> 有效参数（纯函数，glass.dart 消费）
// ---------------------------------------------------------------------------

/// 某一档位实际生效的玻璃参数。
class EffectiveGlassParams {
  const EffectiveGlassParams({
    required this.opacity,
    required this.refraction,
    required this.blur,
    required this.thickness,
    required this.rimHighlight,
    required this.dispersion,
  });

  final double opacity;
  final double refraction;
  final double blur;
  final double thickness;
  final double rimHighlight;
  final double dispersion;
}

/// 按档位解析有效参数：
/// light = 弱参数预设；standard/high = 默认参数预设；
/// custom = 高级参数字段原值。off 返回 null。
EffectiveGlassParams? effectiveGlassParams(AppearanceConfig config) {
  const d = AppearanceConfig.defaults;
  return switch (config.glassTier) {
    GlassTier.off => null,
    GlassTier.light => const EffectiveGlassParams(
      opacity: 0.72,
      refraction: 26,
      blur: 1.5,
      thickness: 12,
      rimHighlight: 0.22,
      dispersion: 0,
    ),
    GlassTier.standard || GlassTier.high => EffectiveGlassParams(
      opacity: d.glassOpacity,
      refraction: d.refraction,
      blur: d.blur,
      thickness: d.thickness,
      rimHighlight: config.glassTier == GlassTier.high ? 0.5 : d.rimHighlight,
      dispersion: 0,
    ),
    GlassTier.custom => EffectiveGlassParams(
      opacity: config.glassOpacity,
      refraction: config.refraction,
      blur: config.blur,
      thickness: config.thickness,
      rimHighlight: config.rimHighlight,
      dispersion: config.dispersion,
    ),
  };
}

/// 自动降级：把档位降 [steps] 级（custom/high -> standard -> light -> off）。
GlassTier downgradedTier(GlassTier tier, int steps) {
  if (steps <= 0) return tier;
  const order = [
    GlassTier.off,
    GlassTier.light,
    GlassTier.standard,
    GlassTier.high,
    GlassTier.custom,
  ];
  final i = order.indexOf(tier);
  // custom 与 high 同为 ultra，降级先落到 standard。
  final effective = tier == GlassTier.custom ? 3 : i;
  return order[math.max(0, effective - steps)];
}

// ---------------------------------------------------------------------------
// 壁纸取色（纯函数，可单测）
// ---------------------------------------------------------------------------

/// 从 ARGB 像素样本提取主色：4bit/通道直方图分桶，
/// 按「数量 × 饱和度权重」选桶，返回桶内平均色。
/// 忽略近透明像素；样本为空返回 null。
int? extractDominantColor(Iterable<int> argbSamples) {
  final buckets = <int, _Bucket>{};
  for (final argb in argbSamples) {
    final a = (argb >> 24) & 0xFF;
    if (a < 128) continue;
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    final key = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
    final bucket = buckets.putIfAbsent(key, _Bucket.new);
    bucket.count++;
    bucket.r += r;
    bucket.g += g;
    bucket.b += b;
  }
  if (buckets.isEmpty) return null;
  _Bucket? best;
  var bestScore = -1.0;
  for (final bucket in buckets.values) {
    final r = bucket.r / bucket.count;
    final g = bucket.g / bucket.count;
    final b = bucket.b / bucket.count;
    final maxC = math.max(r, math.max(g, b));
    final minC = math.min(r, math.min(g, b));
    final saturation = maxC == 0 ? 0.0 : (maxC - minC) / maxC;
    // 近黑/近白桶降权，避免背景色抢走主题色；饱和色适度加权。
    final lightness = maxC / 255;
    final extremePenalty = (lightness < 0.06 || lightness > 0.97) ? 0.25 : 1.0;
    final score = bucket.count * (0.35 + saturation) * extremePenalty;
    if (score > bestScore) {
      bestScore = score;
      best = bucket;
    }
  }
  final bucket = best!;
  final r = (bucket.r / bucket.count).round();
  final g = (bucket.g / bucket.count).round();
  final b = (bucket.b / bucket.count).round();
  return 0xFF000000 | (r << 16) | (g << 8) | b;
}

class _Bucket {
  int count = 0;
  int r = 0;
  int g = 0;
  int b = 0;
}

/// 从 RGBA 字节（每像素 4 字节）提取主色，[stride] 为采样步长（像素）。
int? extractDominantColorFromRgba(Uint8List rgba, {int stride = 4}) {
  final samples = <int>[];
  final step = math.max(1, stride) * 4;
  for (var i = 0; i + 3 < rgba.length; i += step) {
    samples.add(
      (rgba[i + 3] << 24) | (rgba[i] << 16) | (rgba[i + 1] << 8) | rgba[i + 2],
    );
  }
  return extractDominantColor(samples);
}

/// 解码图片字节（缩到 64px 宽采样）并提取主色；失败返回 null。
Future<int?> extractDominantColorFromImageBytes(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 64);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    frame.image.dispose();
    codec.dispose();
    if (data == null) return null;
    return extractDominantColorFromRgba(data.buffer.asUint8List(), stride: 2);
  } catch (_) {
    return null;
  }
}
