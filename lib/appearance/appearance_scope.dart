import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'appearance_config.dart';

/// 外观运行时上下文：main.dart 解析配置后注入，
/// 页面/组件（尤其 B 部分布局）从这里读当前配置与派生色板，
/// 不必各自 watch Provider。Palette.of 仍走 ThemeExtension。
class AppearanceScope extends InheritedWidget {
  const AppearanceScope({
    super.key,
    required this.config,
    required this.homeLayout,
    required this.palette,
    required this.effectiveGlassTier,
    required this.reduceMotionActive,
    required this.dynamicColorSupported,
    required super.child,
  });

  final AppearanceConfig config;
  final HomeLayoutConfig homeLayout;

  /// 当前亮度下的派生色板（与 Palette.of(context) 一致）。
  final Palette palette;

  /// 计入自动降级后的实际玻璃档位。
  final GlassTier effectiveGlassTier;

  /// 减少动态效果是否实际生效（配置 + 系统设置合并后）。
  final bool reduceMotionActive;

  /// 设备是否支持系统动态取色（不支持时 B 部分隐藏开关）。
  final bool dynamicColorSupported;

  static AppearanceScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>();

  static AppearanceScope of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, 'AppearanceScope 未注入（应在 main.dart builder 中）');
    return scope!;
  }

  /// 配置或缺省：组件在无 Scope 的测试环境也能工作。
  static AppearanceConfig configOf(BuildContext context) =>
      maybeOf(context)?.config ?? AppearanceConfig.defaults;

  /// 英文正文字体样式（套 fontEn）。
  TextStyle enStyle(TextStyle base) =>
      base.copyWith(fontFamily: config.fontEn.familyName);

  /// 单词标题字体样式（套 fontWord）。
  TextStyle wordStyle(TextStyle base) =>
      base.copyWith(fontFamily: config.fontWord.familyName);

  /// 详情页背景色（detailBackground 配置解析）：
  /// follow -> null（用默认脚手架背景）；solid -> 独立纯色；
  /// wallpaper -> null 但由壁纸层透出（脚手架需透明，见 theme.dart）。
  Color? get detailBackgroundColor => switch (config.detailBackground) {
    DetailBackground.follow => null,
    DetailBackground.wallpaper => null,
    DetailBackground.solid =>
      config.detailBackgroundColor == null
          ? palette.surface
          : Color(config.detailBackgroundColor!),
  };

  @override
  bool updateShouldNotify(AppearanceScope oldWidget) =>
      config != oldWidget.config ||
      homeLayout != oldWidget.homeLayout ||
      palette != oldWidget.palette ||
      effectiveGlassTier != oldWidget.effectiveGlassTier ||
      reduceMotionActive != oldWidget.reduceMotionActive ||
      dynamicColorSupported != oldWidget.dynamicColorSupported;
}
