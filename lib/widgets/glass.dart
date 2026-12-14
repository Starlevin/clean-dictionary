import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart' as prism;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../appearance/appearance_scope.dart';
import '../design_tokens.dart';
import '../providers/providers.dart';

/// 液态玻璃接入层：真正的玻璃来自 prism_ui（FlClash 同款，
/// packages/prism_ui/shaders/liquid_glass.frag 做背景采样、边缘折射与高光），
/// 这里只做主题参数与档位适配，不用 BackdropFilter 冒充。
///
/// 档位（AppearanceConfig.glassTier）：
/// off = 轻量原生表面；light/standard = prism standard 质量；
/// high/custom = prism ultra 质量（custom 用高级参数），
/// 由 main 的 LiquidGlassScope 下发开关与质量。

/// 给 prism 组件用的主题：色值与配置派生色板同源，深浅独立配置。
prism.ThemeData prismTheme(
  Brightness brightness, {
  String? fontFamily,
  Palette? palette,
}) {
  final p =
      palette ?? (brightness == Brightness.dark ? Palette.dark : Palette.light);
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

/// 玻璃样式：档位决定参数集（见 effectiveGlassParams），
/// 高级参数映射：glassOpacity->tint alpha、refraction->refraction、
/// blur->blur、thickness->bevel、rimHighlight->rim、
/// dispersion->dispersion、tintColor->tint 色。
/// contrast/saturation/rimWidth 等按深浅主题独立给（prism 调校值）。
/// [config] 为 null 时从 AppearanceScope 读，再缺省用默认配置；
/// [tierOverride] 供自动降级后的实际档位使用。
prism.LiquidGlassStyle glassStyle(
  BuildContext context, {
  bool thick = false,
  AppearanceConfig? config,
  GlassTier? tierOverride,
}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final p = Palette.of(context);
  final cfg = config ?? AppearanceScope.configOf(context);
  final effective = tierOverride == null
      ? cfg
      : cfg.copyWith(glassTier: tierOverride);
  final params =
      effectiveGlassParams(effective) ??
      effectiveGlassParams(AppearanceConfig.defaults)!;
  final tintBase = cfg.tintColor != null
      ? Color(cfg.tintColor!)
      : (dark ? p.surface : Colors.white);
  // thick 只微增不透明度：此前 +0.12 使标准档 tint 达 0.64，
  // 叠加静态背景时折射几乎不可辨（0.11.3 装机复现）。
  final opacity = (params.opacity + (thick ? 0.05 : 0)).clamp(0.0, 0.97);
  if (dark) {
    return prism.LiquidGlassStyle(
      tint: tintBase.withValues(alpha: opacity),
      contrast: -0.4,
      blur: params.blur,
      refraction: params.refraction + (thick ? 12 : 0),
      bevel: params.thickness + (thick ? 4 : 0),
      saturation: 2.2,
      rim: params.rimHighlight * 0.8,
      rimWidth: 1.2,
      rimTail: 0.17,
      rimFocus: 1,
      rimAdded: 0.38,
      dispersion: params.dispersion,
      hairlineSide: 0.75,
    );
  }
  // 浅色收边：rim/hairline 压低，避免每个玻璃件都带一圈描边。
  return prism.LiquidGlassStyle(
    tint: tintBase.withValues(alpha: opacity),
    contrast: 0.4,
    blur: params.blur,
    refraction: params.refraction + (thick ? 12 : 0),
    bevel: params.thickness + (thick ? 4 : 0),
    saturation: 1.7,
    rim: params.rimHighlight * 0.8,
    rimWidth: 1.2,
    dispersion: params.dispersion,
    hairlineSide: 0.4,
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
    final appearance = ref.watch(appearanceStateProvider);
    final config = appearance.config;
    final tier = appearance.effectiveGlassTier;
    final p = Palette.of(context);
    // 未指定半径时用配置默认圆角（默认 24，现有圆形按钮仍为正圆）。
    final radius = borderRadius ?? BorderRadius.circular(config.cornerRadius);
    if (tier == GlassTier.off) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: radius,
          // 浅色描边减半透明：只留一点轮廓，不满屏框线。
          border: Border.all(
            color: dark ? p.divider : p.divider.withValues(alpha: 0.55),
          ),
          boxShadow: config.shadowStrength <= 0
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: (dark ? 0.18 : 0.02) * config.shadowStrength,
                    ),
                    blurRadius: (dark ? 10 : 20) * config.shadowStrength,
                    offset: Offset(0, dark ? 3 : 2),
                  ),
                ],
        ),
        child: child,
      );
    }
    return prism.LiquidGlass(
      style: glassStyle(
        context,
        thick: thick,
        config: config,
        tierOverride: tier,
      ),
      borderRadius: radius,
      pressed: pressed,
      // 浅色软阴影：低透明、大模糊、小偏移，避开硬阴影廉价感；
      // 深色维持原样。shadowStrength 滑杆仍等比作用。
      shadows: config.shadowStrength <= 0
          ? const []
          : [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha:
                      (Theme.of(context).brightness == Brightness.dark
                          ? 0.22
                          : 0.02) *
                      config.shadowStrength,
                ),
                blurRadius:
                    (Theme.of(context).brightness == Brightness.dark
                        ? 14
                        : 22) *
                    config.shadowStrength,
                offset: Offset(
                  0,
                  (Theme.of(context).brightness == Brightness.dark ? 4 : 2) *
                      config.shadowStrength,
                ),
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
    final scope = AppearanceScope.maybeOf(context);
    final spring = scope?.config.springStrength ?? 0.5;
    final reduceMotion =
        scope?.reduceMotionActive ?? MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onPressed,
        // 弹簧强度：越强回弹越快、过冲越明显；减少动态时无动画。
        child: AnimatedScale(
          scale: _pressed ? 1 - 0.04 - 0.06 * spring : 1,
          duration: reduceMotion
              ? Duration.zero
              : Duration(milliseconds: (280 - 160 * spring).round()),
          curve: spring > 0.66 ? Curves.easeOutBack : Curves.easeOutCubic,
          child: GlassSurface(
            pressed: _pressed,
            // 图标按钮恒为圆形（有道式圆形玻璃钮），不受配置圆角影响。
            borderRadius: BorderRadius.circular(widget.size / 2),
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
