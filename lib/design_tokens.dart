import 'package:flutter/material.dart';

/// Lexisle 设计系统：颜色、字号、间距、圆角的唯一来源。
/// 页面与组件禁止再随手定义颜色/字号，一律从这里取。
abstract final class AppColors {
  // 浅色
  static const lightBackground = Color(0xFFF5F6FA);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightTextPrimary = Color(0xFF171A21);
  static const lightTextSecondary = Color(0xFF667085);
  static const lightTextTertiary = Color(0xFF98A2B3);
  static const lightDivider = Color(0xFFE8EBF0);
  static const lightBrand = Color(0xFF4267D5);

  // 深色
  static const darkBackground = Color(0xFF101217);
  static const darkSurface = Color(0xFF191D25);
  static const darkSurfaceAlt = Color(0xFF22262F);
  static const darkTextPrimary = Color(0xFFF2F4F8);
  static const darkTextSecondary = Color(0xFFA1A8B5);
  static const darkTextTertiary = Color(0xFF858D9B);
  static const darkDivider = Color(0xFF2A2F3A);
  static const darkBrand = Color(0xFF91AAFF);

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

  static const light = Palette(
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceAlt: Color(0xFFEFF1F5),
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textTertiary: AppColors.lightTextTertiary,
    divider: AppColors.lightDivider,
    brand: AppColors.lightBrand,
    onBrand: Color(0xFFFFFFFF),
    brandSoft: Color(0xFFE9EDFB),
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
    onBrand: Color(0xFF10182E),
    brandSoft: Color(0xFF232C47),
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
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

  /// 列表/每日一词中的英文单词。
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
