import 'package:flutter/material.dart';

/// Lexisle 设计系统：颜色、字号、间距、圆角的唯一来源。
/// 页面与组件禁止再随手定义颜色/字号，一律从这里取。
abstract final class AppColors {
  // 纸白浅色 + 淡蓝（0.8.0 定稿：纯黑淡蓝）。
  // 冰蓝 #B9DFFF 在白底上对比不足，浅色品牌色用加深的淡蓝保证可读，
  // 冰蓝本体只作深色点亮与浅色选中底。
  static const lightBackground = Color(0xFFFAF8F3);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightTextPrimary = Color(0xFF201D19);
  static const lightTextSecondary = Color(0xFF5F5A52);
  // 0.11.1 可读性：小字/提示色在纸白 #FAF8F3 上须 ≥4.5:1。
  // 旧 #8A8478 仅 3.50:1，#6B655A 为 5.44:1（白卡 5.78:1、
  // surfaceAlt 4.98:1、brandSoft 4.76:1），对比度有测试断言。
  static const lightTextTertiary = Color(0xFF6B655A);
  static const lightDivider = Color(0xFFE7E2D8);
  // 品牌淡蓝加深一档：小字在纸白 5.84:1、brandSoft 底 5.11:1。
  static const lightBrand = Color(0xFF38648F);

  // 中性深色：不用深蓝/蓝黑底，文字暖白，冰蓝只点亮
  // 播放、选中、焦点与玻璃高光。
  static const darkBackground = Color(0xFF0A0A0A);
  static const darkSurface = Color(0xFF161616);
  static const darkSurfaceAlt = Color(0xFF202020);
  static const darkTextPrimary = Color(0xFFF5F1E8);
  static const darkTextSecondary = Color(0xFFB8B2A6);
  static const darkTextTertiary = Color(0xFF8A8578);
  static const darkDivider = Color(0xFF2A2A2A);
  static const darkBrand = Color(0xFFB9DFFF);

  /// 冰蓝点亮色（深色播放/选中/焦点/玻璃高光）。
  static const iceBlue = Color(0xFFB9DFFF);

  /// 红只用于危险操作与错误，绿只用于成功状态。
  static const danger = Color(0xFFD64545);
  static const success = Color(0xFF3E9B63);
}

/// 按亮度取色的一组语义色，组件只认语义不认明暗。
class Palette {
  const Palette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.divider,
    required this.brand,
    required this.onBrand,
    required this.brandSoft,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color divider;
  final Color brand;
  final Color onBrand;

  /// 品牌色低透明底：图标底、选中态、标签底。
  final Color brandSoft;

  @override
  bool operator ==(Object other) =>
      other is Palette &&
      other.background == background &&
      other.surface == surface &&
      other.surfaceAlt == surfaceAlt &&
      other.textPrimary == textPrimary &&
      other.textSecondary == textSecondary &&
      other.textTertiary == textTertiary &&
      other.divider == divider &&
      other.brand == brand &&
      other.onBrand == onBrand &&
      other.brandSoft == brandSoft;

  @override
  int get hashCode => Object.hash(
    background,
    surface,
    surfaceAlt,
    textPrimary,
    textSecondary,
    textTertiary,
    divider,
    brand,
    onBrand,
    brandSoft,
  );

  static const light = Palette(
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceAlt: Color(0xFFF1EEE6),
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textTertiary: AppColors.lightTextTertiary,
    divider: AppColors.lightDivider,
    brand: AppColors.lightBrand,
    onBrand: Color(0xFFFFFFFF),
    brandSoft: Color(0xFFDCEBFA),
  );

  static const dark = Palette(
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceAlt: AppColors.darkSurfaceAlt,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textTertiary: AppColors.darkTextTertiary,
    divider: AppColors.darkDivider,
    brand: AppColors.darkBrand,
    onBrand: Color(0xFF0A0A0A),
    brandSoft: Color(0xFF1E2A36),
  );

  /// OLED 纯黑（首次默认）：背景 #000，卡面中性 #111，暖白字，
  /// 冰蓝 #B9DFFF 只点亮播放/选中/焦点/玻璃高光，无蓝黑底、无蓝滤镜。
  static const oled = Palette(
    background: Color(0xFF000000),
    surface: Color(0xFF111111),
    surfaceAlt: Color(0xFF1C1C1C),
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textTertiary: AppColors.darkTextTertiary,
    divider: Color(0xFF262626),
    brand: AppColors.iceBlue,
    onBrand: Color(0xFF0A0A0A),
    brandSoft: Color(0xFF1E2A36),
  );

  Palette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? divider,
    Color? brand,
    Color? onBrand,
    Color? brandSoft,
  }) {
    return Palette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      divider: divider ?? this.divider,
      brand: brand ?? this.brand,
      onBrand: onBrand ?? this.onBrand,
      brandSoft: brandSoft ?? this.brandSoft,
    );
  }

  /// 由种子色（自定义主题色 / 系统动态色 / 壁纸主色）派生整套色板：
  /// 品牌色按亮度校正到可读区间，背景/表面/分割线只带极淡的种子色相，
  /// 文字色保持默认以保证对比度。[oled] 时背景强制纯黑。
  factory Palette.fromSeed(
    Color seed, {
    required Brightness brightness,
    bool oled = false,
  }) {
    final dark = brightness == Brightness.dark;
    final base = oled ? Palette.oled : (dark ? Palette.dark : Palette.light);
    final hsl = HSLColor.fromColor(seed);
    // 近灰种子（饱和度太低）不强行染色，品牌色回退默认。
    if (hsl.saturation < 0.08) return base;
    final brandHsl = hsl
        .withSaturation(hsl.saturation.clamp(0.35, 0.85).toDouble())
        .withLightness(
          dark
              ? hsl.lightness.clamp(0.62, 0.78).toDouble()
              : hsl.lightness.clamp(0.32, 0.48).toDouble(),
        );
    final brand = brandHsl.toColor();
    Color tint(Color c, double amount) =>
        Color.lerp(c, hsl.withLightness(dark ? 0.5 : 0.55).toColor(), amount)!;
    return base.copyWith(
      background: oled ? const Color(0xFF000000) : tint(base.background, 0.05),
      surface: tint(base.surface, dark ? 0.06 : 0.03),
      surfaceAlt: tint(base.surfaceAlt, 0.08),
      divider: tint(base.divider, 0.10),
      brand: brand,
      onBrand: brand.computeLuminance() > 0.45
          ? const Color(0xFF0A0A0A)
          : Colors.white,
      brandSoft: Color.lerp(base.surface, brand, dark ? 0.22 : 0.14)!,
    );
  }

  /// 优先取主题里注册的配置派生色板（appTheme 注入），
  /// 没有时按亮度回退默认浅/深色板。
  static Palette of(BuildContext context) {
    final ext = Theme.of(context).extension<PaletteThemeExtension>();
    if (ext != null) return ext.palette;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}

/// 把配置派生的 Palette 注册进 ThemeData，Palette.of 据此取色。
class PaletteThemeExtension extends ThemeExtension<PaletteThemeExtension> {
  const PaletteThemeExtension(this.palette);

  final Palette palette;

  @override
  PaletteThemeExtension copyWith({Palette? palette}) =>
      PaletteThemeExtension(palette ?? this.palette);

  @override
  PaletteThemeExtension lerp(PaletteThemeExtension? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return PaletteThemeExtension(
      Palette(
        background: mix(palette.background, other.palette.background),
        surface: mix(palette.surface, other.palette.surface),
        surfaceAlt: mix(palette.surfaceAlt, other.palette.surfaceAlt),
        textPrimary: mix(palette.textPrimary, other.palette.textPrimary),
        textSecondary: mix(palette.textSecondary, other.palette.textSecondary),
        textTertiary: mix(palette.textTertiary, other.palette.textTertiary),
        divider: mix(palette.divider, other.palette.divider),
        brand: mix(palette.brand, other.palette.brand),
        onBrand: mix(palette.onBrand, other.palette.onBrand),
        brandSoft: mix(palette.brandSoft, other.palette.brandSoft),
      ),
    );
  }
}

/// 字号与字重规范。正文 400，标题 500/600，不用 700+，不加中文字符间距。
abstract final class AppType {
  static const pageTitle = TextStyle(
    fontSize: 23,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );
  static const sectionTitle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.35,
  );
  static const body = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );
  static const bodySmall = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );
  static const secondary = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );
  static const caption = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );
  static const navLabel = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.2,
  );

  /// 详情页英文单词标题。
  static const wordTitle = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  /// 列表中的英文单词。
  static const wordInline = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  /// 音标。
  static const phonetic = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );

  /// 词性标注。
  static const pos = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.5,
  );
}

/// 4/8pt 间距与圆角。
abstract final class AppSpace {
  static const pageMargin = 16.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const sectionGap = 24.0;
  static const radius = 10.0;
  static const radiusSmall = 8.0;
  static const radiusSearch = 14.0;
  static const minTap = 44.0;
  static const icon = 22.0;
}
