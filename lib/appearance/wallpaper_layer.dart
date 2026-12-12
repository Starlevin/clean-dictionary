import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'appearance_config.dart';

/// 壁纸背景层：包在所有页面之后、prism LiquidGlassHost 之内，
/// 这样液态玻璃能采样到壁纸做折射。
///
/// - builtin：程序渐变色面（多色光晕），深浅独立配色；
/// - image：应用目录内的图片文件，支持 scale/offset 裁剪；
/// - brightness/blur/scrim 按配置应用；复杂背景（图片）自动补
///   最低蒙层保证文字对比度。
/// 壁纸激活时脚手架背景在 theme.dart 中置透明，壁纸才能透出。
class WallpaperBackground extends StatelessWidget {
  const WallpaperBackground({
    super.key,
    required this.config,
    required this.palette,
    required this.brightness,
  });

  final AppearanceConfig config;
  final Palette palette;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final dark = brightness == Brightness.dark;
    final wallpaper = config.wallpaperFor(dark: dark);
    if (!wallpaper.isActive) {
      return ColoredBox(color: palette.background);
    }
    // 复杂背景自动蒙层下限：图片 > 内置渐变；深色再加一档。
    final minScrim = wallpaper.kind == WallpaperKind.image
        ? (dark ? 0.34 : 0.28)
        : (dark ? 0.22 : 0.18);
    final scrim = wallpaper.scrim < minScrim ? minScrim : wallpaper.scrim;

    Widget layer = switch (wallpaper.kind) {
      WallpaperKind.builtin => _BuiltinWallpaperPaint(
        builtinId: wallpaper.builtinId!,
        dark: dark,
      ),
      WallpaperKind.image => Image.file(
        File(wallpaper.path!),
        fit: BoxFit.cover,
        alignment: Alignment(wallpaper.offsetX, wallpaper.offsetY),
        errorBuilder: (_, _, _) => ColoredBox(color: palette.background),
      ),
      WallpaperKind.none => ColoredBox(color: palette.background),
    };

    if (wallpaper.scale > 1) {
      layer = Transform.scale(
        scale: wallpaper.scale,
        alignment: Alignment(wallpaper.offsetX, wallpaper.offsetY),
        child: layer,
      );
    }
    if (wallpaper.blur > 0) {
      layer = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: wallpaper.blur,
          sigmaY: wallpaper.blur,
          tileMode: TileMode.clamp,
        ),
        child: layer,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: palette.background),
        layer,
        if (wallpaper.brightness != 0)
          ColoredBox(
            color: (wallpaper.brightness > 0 ? Colors.white : Colors.black)
                .withValues(alpha: wallpaper.brightness.abs() * 0.55),
          ),
        // 蒙层：均匀底 + 上下渐强，保标题与底栏文字对比度。
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                palette.background.withValues(
                  alpha: (scrim + 0.12).clamp(0, 0.92),
                ),
                palette.background.withValues(alpha: scrim),
                palette.background.withValues(
                  alpha: (scrim + 0.16).clamp(0, 0.92),
                ),
              ],
              stops: const [0, 0.45, 1],
            ),
          ),
        ),
      ],
    );
  }
}

/// 内置壁纸的程序渐变：底色线性渐变 + 几个径向光晕，
/// 颜色按深浅独立给，玻璃折射能采到真实的色彩变化。
class _BuiltinWallpaperPaint extends StatelessWidget {
  const _BuiltinWallpaperPaint({required this.builtinId, required this.dark});

  final String builtinId;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BuiltinWallpaperPainter(builtinId: builtinId, dark: dark),
      size: Size.infinite,
    );
  }
}

class _BuiltinWallpaperPainter extends CustomPainter {
  const _BuiltinWallpaperPainter({required this.builtinId, required this.dark});

  final String builtinId;
  final bool dark;

  /// (底色渐变, 光晕色列表) 深浅各一套。
  (List<Color>, List<Color>) get _colors {
    return switch ((builtinId, dark)) {
      ('aurora', false) => (
        [
          const Color(0xFFDCEEF2),
          const Color(0xFFB9DDE8),
          const Color(0xFFD9E4F5),
        ],
        [
          const Color(0xFF3FA7C4),
          const Color(0xFF5FBF9F),
          const Color(0xFF7E8FE0),
        ],
      ),
      ('aurora', true) => (
        [
          const Color(0xFF0A1E2A),
          const Color(0xFF0D2B33),
          const Color(0xFF14213D),
        ],
        [
          const Color(0xFF1E7A96),
          const Color(0xFF1F8A6B),
          const Color(0xFF44539E),
        ],
      ),
      ('sunset', false) => (
        [
          const Color(0xFFFBEEDD),
          const Color(0xFFF6D9C0),
          const Color(0xFFF3C6C6),
        ],
        [
          const Color(0xFFE88A63),
          const Color(0xFFF2B25C),
          const Color(0xFFD96C8A),
        ],
      ),
      ('sunset', true) => (
        [
          const Color(0xFF2A1610),
          const Color(0xFF331A14),
          const Color(0xFF2A1220),
        ],
        [
          const Color(0xFFB8542E),
          const Color(0xFFC47A2E),
          const Color(0xFF9E3D5C),
        ],
      ),
      ('forest', false) => (
        [
          const Color(0xFFE4F0E2),
          const Color(0xFFCDE3CC),
          const Color(0xFFE8EFD8),
        ],
        [
          const Color(0xFF5FA878),
          const Color(0xFF8FBC6B),
          const Color(0xFF3E7C6B),
        ],
      ),
      ('forest', true) => (
        [
          const Color(0xFF0C2014),
          const Color(0xFF10281A),
          const Color(0xFF14261A),
        ],
        [
          const Color(0xFF2E6B45),
          const Color(0xFF4E7C3A),
          const Color(0xFF1F5C4D),
        ],
      ),
      ('ink', false) => (
        [
          const Color(0xFFE2E8F5),
          const Color(0xFFC9D4EC),
          const Color(0xFFDCE2F2),
        ],
        [
          const Color(0xFF6E83B8),
          const Color(0xFF4A5E96),
          const Color(0xFF8A7EB8),
        ],
      ),
      ('ink', true) => (
        [
          const Color(0xFF0B1020),
          const Color(0xFF101830),
          const Color(0xFF141226),
        ],
        [
          const Color(0xFF33477E),
          const Color(0xFF24365F),
          const Color(0xFF3D3468),
        ],
      ),
      ('rose', false) => (
        [
          const Color(0xFFFBE9F0),
          const Color(0xFFF6D3E0),
          const Color(0xFFF3DCE8),
        ],
        [
          const Color(0xFFD67FA0),
          const Color(0xFFE8A0B4),
          const Color(0xFFB87AB8),
        ],
      ),
      ('rose', true) => (
        [
          const Color(0xFF28101A),
          const Color(0xFF331420),
          const Color(0xFF241226),
        ],
        [
          const Color(0xFF9E3D63),
          const Color(0xFFB8547A),
          const Color(0xFF6E3D7A),
        ],
      ),
      ('paperWarm', false) => (
        [
          const Color(0xFFF7F0E3),
          const Color(0xFFF1E4CC),
          const Color(0xFFF5EAD6),
        ],
        [
          const Color(0xFFD9B98A),
          const Color(0xFFC99A63),
          const Color(0xFFE3CDA3),
        ],
      ),
      ('paperWarm', true) => (
        [
          const Color(0xFF241A10),
          const Color(0xFF2E2114),
          const Color(0xFF281C12),
        ],
        [
          const Color(0xFF8A5A2B),
          const Color(0xFF6E4A24),
          const Color(0xFF9E7A45),
        ],
      ),
      _ => (
        [const Color(0xFFF5F6FA), const Color(0xFFE9EDFB)],
        [const Color(0xFF91AAFF)],
      ),
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final (base, glows) = _colors;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: base,
        ).createShader(rect),
    );
    // 光晕位置固定（确定性渲染，截图/金样稳定）。
    const centers = [
      Offset(0.18, 0.16),
      Offset(0.85, 0.34),
      Offset(0.42, 0.88),
    ];
    final radius = size.longestSide * 0.55;
    for (var i = 0; i < glows.length && i < centers.length; i++) {
      final center = Offset(
        centers[i].dx * size.width,
        centers[i].dy * size.height,
      );
      final glowRect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              glows[i].withValues(alpha: dark ? 0.5 : 0.42),
              glows[i].withValues(alpha: 0),
            ],
          ).createShader(glowRect),
      );
    }
  }

  @override
  bool shouldRepaint(_BuiltinWallpaperPainter oldDelegate) =>
      builtinId != oldDelegate.builtinId || dark != oldDelegate.dark;
}
