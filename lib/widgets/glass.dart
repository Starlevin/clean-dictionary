import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart' as prism;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../design_tokens.dart';
import '../providers/providers.dart';

/// 液态玻璃接入层：真正的玻璃来自 prism_ui（FlClash 同款，
/// packages/prism_ui/shaders/liquid_glass.frag 做背景采样、边缘折射与高光），
/// 这里只做主题参数与档位适配，不用 BackdropFilter 冒充。
///
/// 档位：off = 轻量原生表面；standard / ultra = prism_ui 的
/// LiquidGlassQuality.standard / .ultra，由 LiquidGlassScope 下发。

/// 给 prism 组件用的主题：色值与 design_tokens 同源，深浅独立配置。
prism.ThemeData prismTheme(Brightness brightness, {String? fontFamily}) {
  final p = brightness == Brightness.dark ? Palette.dark : Palette.light;
  final scheme = prism.ColorScheme(
    brightness: brightness,
    primary: p.brand,
    onPrimary: p.onBrand,
    primaryContainer: p.brandSoft,
    onPrimaryContainer: p.textPrimary,
    secondary: p.brand,
    onSecondary: p.onBrand,
    secondaryContainer: p.surfaceAlt,
    onSecondaryContainer: p.textPrimary,
    error: AppColors.danger,
    onError: Colors.white,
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
  return prism.ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamily == null ? null : const ['NotoSansCJK'],
  );
}

/// 玻璃样式：透明度/折射/高光/染色按主题独立给。
prism.LiquidGlassStyle glassStyle(BuildContext context, {bool thick = false}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final p = Palette.of(context);
  if (dark) {
    return prism.LiquidGlassStyle(
      tint: p.surface.withValues(alpha: thick ? 0.66 : 0.52),
      contrast: -0.4,
      blur: 2.5,
      refraction: thick ? 72 : 60,
      bevel: thick ? 24 : 20,
      saturation: 2.2,
      rim: 0.34,
      rimWidth: 1.2,
      rimTail: 0.17,
      rimFocus: 1,
      rimAdded: 0.38,
      hairlineSide: 0.75,
    );
  }
  return prism.LiquidGlassStyle(
    tint: Colors.white.withValues(alpha: thick ? 0.62 : 0.5),
    contrast: 0.4,
    blur: 2.5,
    refraction: thick ? 72 : 60,
    bevel: thick ? 24 : 20,
    saturation: 1.7,
    rim: 0.5,
    rimWidth: 1.2,
    hairlineSide: 0.6,
  );
}

/// 玻璃表面：档位关闭时退回轻量原生表面（实底 + 细边），
/// 标准/极致时是 prism 的真液态玻璃窗格。
class GlassSurface extends ConsumerWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius,
    this.thick = false,
    this.pressed = false,
  });

  final Widget child;

  /// null 表示胶囊形（prism 默认 pill）。
  final BorderRadius? borderRadius;
  final bool thick;
  final bool pressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quality =
        ref.watch(glassQualityProvider).value ?? GlassQuality.standard;
    final p = Palette.of(context);
    if (quality == GlassQuality.off) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: borderRadius ?? BorderRadius.circular(999),
          border: Border.all(color: p.divider),
        ),
        child: child,
      );
    }
    return prism.LiquidGlass(
      style: glassStyle(context, thick: thick),
      borderRadius: borderRadius,
      pressed: pressed,
      shadows: [
        BoxShadow(
          color: Colors.black.withValues(
            alpha: Theme.of(context).brightness == Brightness.dark
                ? 0.22
                : 0.06,
          ),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
      child: child,
    );
  }
}

/// 圆形液态玻璃图标按钮（设置、返回、收藏、发音等）。
class GlassIconButton extends StatefulWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.size = 44,
    this.iconSize = 22,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;
  final double iconSize;

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: GlassSurface(
          pressed: _pressed,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Icon(
              widget.icon,
              size: widget.iconSize,
              color: widget.color ?? p.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// 导航 Dock 用的线性字形（prism Glyph，24 网格、1.8 描边）。
abstract final class DockGlyphs {
  static const search = prism.Glyphs.search;

  static const bookmark = prism.Glyph([
    prism.GlyphPolyline([
      prism.GlyphVertex(6.5, 3.8, 1.6),
      prism.GlyphVertex(17.5, 3.8, 1.6),
      prism.GlyphVertex(17.5, 20.4, 1.2),
      prism.GlyphVertex(12, 16.2),
      prism.GlyphVertex(6.5, 20.4, 1.2),
      prism.GlyphVertex(6.5, 3.8, 1.6),
    ], role: prism.GlyphRole.line),
  ]);

  static const history = prism.Glyph([
    prism.GlyphArc(12, 12, 8.2, -50, 300, role: prism.GlyphRole.line),
    prism.GlyphPolyline([
      prism.GlyphVertex(3.6, 5.2),
      prism.GlyphVertex(4.1, 9.4),
      prism.GlyphVertex(8.2, 8.6),
    ], role: prism.GlyphRole.line),
    prism.GlyphPolyline([
      prism.GlyphVertex(12, 7.6),
      prism.GlyphVertex(12, 12.2),
      prism.GlyphVertex(15.4, 14),
    ], role: prism.GlyphRole.line),
  ]);
}
