import 'package:flutter/material.dart';

import 'appearance/appearance_config.dart';
import 'design_tokens.dart';

/// Material 3 主题。色板默认来自 design_tokens，
/// 传 [config]/[palette] 时按外观配置派生（品牌色/动态色/壁纸取色
/// 已在 main 解析为 palette；字体、行高、密度、圆角、导航在此落地）。
ThemeData appTheme(
  Brightness brightness, {
  String? fontFamily,
  AppearanceConfig? config,
  Palette? palette,
  bool oled = false,
  bool reduceMotion = false,
}) {
  final cfg = config ?? AppearanceConfig.defaults;
  final dark = brightness == Brightness.dark;
  final p =
      palette ??
      (oled && dark ? Palette.oled : (dark ? Palette.dark : Palette.light));
  final wallpaperActive = cfg.wallpaperFor(dark: dark).isActive;
  final effectiveFontFamily = fontFamily ?? cfg.fontZh.familyName;
  final radius = cfg.cornerRadius;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.brand,
    onPrimary: p.onBrand,
    primaryContainer: p.brandSoft,
    onPrimaryContainer: p.textPrimary,
    secondary: p.brand,
    onSecondary: p.onBrand,
    secondaryContainer: p.surfaceAlt,
    onSecondaryContainer: p.textPrimary,
    tertiary: p.brand,
    onTertiary: p.onBrand,
    tertiaryContainer: p.surfaceAlt,
    onTertiaryContainer: p.textPrimary,
    error: AppColors.danger,
    onError: Colors.white,
    errorContainer: p.surfaceAlt,
    onErrorContainer: AppColors.danger,
    surface: p.surface,
    onSurface: p.textPrimary,
    onSurfaceVariant: p.textSecondary,
    surfaceContainerLowest: p.background,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surfaceAlt,
    surfaceContainerHigh: p.surfaceAlt,
    surfaceContainerHighest: p.surfaceAlt,
    outline: p.divider,
    outlineVariant: p.divider,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: p.textPrimary,
    onInverseSurface: p.background,
    inversePrimary: p.brand,
    surfaceTint: Colors.transparent,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    // 壁纸激活时脚手架透明，让 main 的壁纸层透出（玻璃 Host 也能采样）。
    scaffoldBackgroundColor: wallpaperActive
        ? Colors.transparent
        : p.background,
    canvasColor: p.background,
    dividerColor: p.divider,
    fontFamily: effectiveFontFamily,
    fontFamilyFallback: effectiveFontFamily == null
        ? null
        : const ['NotoSansCJK', 'sans-serif'],
    visualDensity: switch (cfg.density) {
      UiDensity.compact => const VisualDensity(horizontal: -2, vertical: -2),
      UiDensity.standard => VisualDensity.standard,
      UiDensity.comfortable => const VisualDensity(horizontal: 1, vertical: 1),
    },
    extensions: [PaletteThemeExtension(p)],
  );

  // 行高：主题文本样式按 lineHeight/1.5 缩放（默认 1.5 时不变）。
  final heightFactor = cfg.lineHeight / 1.5;
  TextStyle scaled(TextStyle? s) => (s ?? const TextStyle()).copyWith(
    height: (s?.height ?? 1.4) * heightFactor,
  );
  final textTheme = base.textTheme
      .apply(
        bodyColor: p.textPrimary,
        displayColor: p.textPrimary,
        decoration: TextDecoration.none,
        fontFamily: effectiveFontFamily,
      )
      .copyWith(
        displayLarge: scaled(base.textTheme.displayLarge),
        displayMedium: scaled(base.textTheme.displayMedium),
        displaySmall: scaled(base.textTheme.displaySmall),
        headlineLarge: scaled(base.textTheme.headlineLarge),
        headlineMedium: scaled(base.textTheme.headlineMedium),
        headlineSmall: scaled(base.textTheme.headlineSmall),
        titleLarge: scaled(base.textTheme.titleLarge),
        titleMedium: scaled(base.textTheme.titleMedium),
        titleSmall: scaled(base.textTheme.titleSmall),
        bodyLarge: scaled(base.textTheme.bodyLarge),
        bodyMedium: scaled(base.textTheme.bodyMedium),
        bodySmall: scaled(base.textTheme.bodySmall),
        labelLarge: scaled(base.textTheme.labelLarge),
        labelMedium: scaled(base.textTheme.labelMedium),
        labelSmall: scaled(base.textTheme.labelSmall),
      );

  RoundedRectangleBorder shape(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));

  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: wallpaperActive ? Colors.transparent : p.background,
      foregroundColor: p.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AppType.pageTitle.copyWith(
        color: p.textPrimary,
        fontFamily: effectiveFontFamily,
        fontFamilyFallback: const ['NotoSansCJK', 'sans-serif'],
      ),
      iconTheme: IconThemeData(color: p.textPrimary, size: AppSpace.icon),
    ),
    iconTheme: IconThemeData(color: p.textSecondary, size: AppSpace.icon),
    dividerTheme: DividerThemeData(color: p.divider, thickness: 1, space: 1),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: shape(radius.clamp(0, 28).toDouble()),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: shape(radius.clamp(8, 32).toDouble()),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(radius.clamp(8, 32).toDouble()),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: shape(radius.clamp(4, 20).toDouble()),
      side: BorderSide(color: p.divider),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: cfg.navStyle == NavStyle.compact
          ? cfg.navHeight.clamp(48, 64).toDouble()
          : cfg.navHeight,
      labelBehavior: cfg.navIconOnly
          ? NavigationDestinationLabelBehavior.alwaysHide
          : NavigationDestinationLabelBehavior.alwaysShow,
      indicatorColor: p.brandSoft,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpace.radius),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => AppType.navLabel.copyWith(
          color: states.contains(WidgetState.selected)
              ? p.brand
              : p.textSecondary,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? p.brand
              : p.textSecondary,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.textSecondary,
      textColor: p.textPrimary,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.pageMargin,
      ),
      minTileHeight: switch (cfg.density) {
        UiDensity.compact => 48,
        UiDensity.standard => 56,
        UiDensity.comfortable => 64,
      },
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      hintStyle: AppType.body.copyWith(color: p.textTertiary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpace.radiusSearch),
        borderSide: BorderSide(color: p.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpace.radiusSearch),
        borderSide: BorderSide(color: p.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpace.radiusSearch),
        borderSide: BorderSide(color: p.brand, width: 1.5),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        textStyle: WidgetStateProperty.all(AppType.secondary),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? p.brand : p.textSecondary,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? p.brandSoft : p.surface,
        ),
        side: WidgetStateProperty.all(BorderSide(color: p.divider)),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
          ),
        ),
        visualDensity: VisualDensity.compact,
      ),
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: reduceMotion
          ? const {
              TargetPlatform.android: _NoAnimationPageTransitionsBuilder(),
              TargetPlatform.iOS: _NoAnimationPageTransitionsBuilder(),
            }
          : const {
              TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
              TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
            },
    ),
  );
}

/// 减少动态效果时的页面转场：直接显示，不做动画。
class _NoAnimationPageTransitionsBuilder extends PageTransitionsBuilder {
  const _NoAnimationPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
