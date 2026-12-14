import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../appearance/appearance_scope.dart';
import '../appearance/wallpaper_layer.dart';
import '../data/platform_files.dart';
import '../design_tokens.dart';
import '../providers/providers.dart';
import '../widgets/glass.dart';
import 'appearance_widgets.dart';
import 'home_layout_editor_page.dart';
import 'home_page.dart' show NavPreview;

/// 外观实验室：顶部实时预览（真实组件小样），下方分组参数。
/// 所有改动经 appearanceProvider 立即生效、防抖落盘。
/// 分组：预设 / 主题 / 壁纸 / 玻璃 / 导航 / 字体阅读 / 首页布局 / 主题分享。
class AppearanceLabPage extends ConsumerStatefulWidget {
  const AppearanceLabPage({super.key});

  @override
  ConsumerState<AppearanceLabPage> createState() => _AppearanceLabPageState();
}

class _AppearanceLabPageState extends ConsumerState<AppearanceLabPage> {
  /// 壁纸编辑针对深色还是浅色（深/浅分别配置）。
  bool? _wallpaperDark;

  static const _brandColors = <int?>[
    null,
    0xFF4267D5,
    0xFF0E7C7B,
    0xFF3E7C4F,
    0xFFD96C4A,
    0xFFB8547A,
    0xFF6E5AA8,
    0xFF8A5A2B,
    0xFF3D4E7A,
    0xFFC0392B,
  ];

  static const _detailBgColors = <int?>[
    null,
    0xFFF7F0E3,
    0xFFFFFFFF,
    0xFFF5F6FA,
    0xFFEAF2EC,
    0xFF101217,
    0xFF1B2340,
  ];

  AppearanceNotifier get _notifier => ref.read(appearanceProvider.notifier);

  void _update(AppearanceConfig Function(AppearanceConfig) update) =>
      _notifier.updateConfig(update);

  /// 高级玻璃参数改动：自动切 custom 档（只在 custom 生效）。
  void _updateGlass(AppearanceConfig Function(AppearanceConfig) update) =>
      _notifier.updateConfig(
        (c) => update(c).copyWith(glassTier: GlassTier.custom),
      );

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceStateProvider);
    final config = appearance.config;
    final scope = AppearanceScope.maybeOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    _wallpaperDark ??= dark;
    return Scaffold(
      appBar: AppBar(title: const Text('外观与个性化')),
      body: Column(
        children: [
          _preview(context, config, scope),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpace.xl),
              children: [
                _presetSection(context, appearance),
                _themeSection(context, config, scope),
                _wallpaperSection(context, config),
                _glassSection(context, config, appearance),
                _navSection(context, config),
                _fontSection(context, config),
                _homeSection(context, config),
                _shareSection(context, appearance),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 实时预览：壁纸层 + 玻璃搜索框 + 单词样 + 按钮 + 导航样
  // -------------------------------------------------------------------------

  Widget _preview(
    BuildContext context,
    AppearanceConfig config,
    AppearanceScope? scope,
  ) {
    final p = Palette.of(context);
    final brightness = Theme.of(context).brightness;
    final wordStyle = TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      height: 1.15,
      color: p.textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.sm,
        AppSpace.pageMargin,
        0,
      ),
      child: Container(
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: p.divider),
          borderRadius: BorderRadius.circular(
            config.cornerRadius.clamp(8, 32).toDouble(),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            config.cornerRadius.clamp(8, 32).toDouble(),
          ),
          child: SizedBox(
            height: 228,
            child: Stack(
              fit: StackFit.expand,
              children: [
                WallpaperBackground(
                  config: config,
                  palette: p,
                  brightness: brightness,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GlassSurface(
                        borderRadius: BorderRadius.circular(22),
                        child: SizedBox(
                          height: 44,
                          child: Row(
                            children: [
                              const SizedBox(width: 14),
                              Icon(
                                Icons.search,
                                size: 20,
                                color: p.textTertiary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '查单词或短语，长句逐词对照',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppType.bodySmall.copyWith(
                                    color: p.textTertiary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'serendipity',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      scope?.wordStyle(wordStyle) ?? wordStyle,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'n. 偶然发现珍宝的运气',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppType.secondary.copyWith(
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton(
                            onPressed: () {},
                            child: const Text('加入生词本'),
                          ),
                        ],
                      ),
                      const Spacer(),
                      NavPreview(config: config),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 预设
  // -------------------------------------------------------------------------

  Widget _presetSection(BuildContext context, AppearanceState appearance) {
    final p = Palette.of(context);
    return LabSection(
      title: '预设',
      subtitle: '一键切换整套外观与首页布局；手动改动后不再标记为当前预设。',
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              // 极简 / 经典 / 学习 + 壁纸玻璃 / 纸感。
              for (final preset in const [
                HomePreset.minimal,
                HomePreset.classic,
                HomePreset.study,
                HomePreset.wallpaperGlass,
                HomePreset.paper,
              ])
                SizedBox(
                  width: 104,
                  child: _presetCard(context, appearance, preset),
                ),
            ],
          ),
        ),
        const LabDivider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.bookmark_add_outlined, color: p.brand),
          title: Text(
            '保存当前外观为预设',
            style: AppType.bodySmall.copyWith(color: p.textPrimary),
          ),
          onTap: () => _savePresetDialog(context),
        ),
        if (appearance.savedPresets.isNotEmpty) ...[
          const LabDivider(),
          for (final pkg in appearance.savedPresets)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                appearance.activePresetName == pkg.name
                    ? Icons.check_circle
                    : Icons.palette_outlined,
                color: appearance.activePresetName == pkg.name
                    ? p.brand
                    : p.textSecondary,
              ),
              title: Text(
                pkg.name,
                style: AppType.bodySmall.copyWith(color: p.textPrimary),
              ),
              subtitle: pkg.description.isEmpty
                  ? null
                  : Text(
                      pkg.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.caption.copyWith(color: p.textSecondary),
                    ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.ios_share_outlined, size: 20),
                    tooltip: '导出这个预设',
                    onPressed: () => _exportPreset(context, pkg.name),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    tooltip: '删除预设',
                    onPressed: () => _notifier.deletePreset(pkg.name),
                  ),
                ],
              ),
              onTap: () => _notifier.quickSwitchPreset(pkg.name),
            ),
        ],
      ],
    );
  }

  Widget _presetCard(
    BuildContext context,
    AppearanceState appearance,
    HomePreset preset,
  ) {
    final p = Palette.of(context);
    final pkg = AppearancePresets.packageFor(preset);
    final active = appearance.activePresetName == pkg.name;
    final (icon, label) = switch (preset) {
      HomePreset.classic => (Icons.menu_book_outlined, '经典'),
      HomePreset.ai => (Icons.menu_book_outlined, '经典'),
      HomePreset.wallpaperGlass => (Icons.wallpaper_outlined, '壁纸玻璃'),
      HomePreset.paper => (Icons.article_outlined, '纸感'),
      HomePreset.minimal => (Icons.spa_outlined, '极简'),
      HomePreset.study => (Icons.school_outlined, '学习'),
    };
    return InkWell(
      onTap: () => _notifier.applyPreset(preset),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        decoration: BoxDecoration(
          color: active ? p.brandSoft : p.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? p.brand : p.divider),
        ),
        child: Column(
          children: [
            Icon(icon, size: 22, color: active ? p.brand : p.textSecondary),
            const SizedBox(height: AppSpace.xs),
            Text(
              label,
              style: AppType.caption.copyWith(
                color: active ? p.brand : p.textPrimary,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _savePresetDialog(BuildContext context) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('保存当前外观'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(
            labelText: '预设名称',
            hintText: '如：我的夜间玻璃',
            border: OutlineInputBorder(),
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    if (AppearancePresets.all.any((pkg) => pkg.name == name)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('与内置预设同名，请换个名称')));
      return;
    }
    _notifier.saveCurrentAsPreset(name);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('已保存预设「$name」')));
  }

  // -------------------------------------------------------------------------
  // 主题
  // -------------------------------------------------------------------------

  Widget _themeSection(
    BuildContext context,
    AppearanceConfig config,
    AppearanceScope? scope,
  ) {
    return LabSection(
      title: '主题',
      children: [
        LabChips<AppThemeMode>(
          label: '主题模式',
          options: const [
            (AppThemeMode.oled, 'OLED 纯黑'),
            (AppThemeMode.light, '纸白浅色'),
            (AppThemeMode.dark, '中性深色'),
            (AppThemeMode.system, '跟随系统'),
          ],
          selected: config.themeMode,
          onSelected: (v) => _update((c) => c.copyWith(themeMode: v)),
        ),
        const LabDivider(),
        LabColorSwatches(
          label: '自定义主题色',
          hint: '优先级最高；选「默认」则用动态取色 / 壁纸取色 / 内置色板。',
          colors: _brandColors,
          selected: config.brandColor,
          onSelected: (v) => _update((c) => c.copyWith(brandColor: v)),
        ),
        // 动态取色：设备不支持时不显示开关（不做假开关）。
        if (scope?.dynamicColorSupported ?? false) ...[
          const LabDivider(),
          LabSwitch(
            label: '系统动态取色',
            subtitle: '跟随 Android 系统壁纸色板（自定义主题色优先）',
            value: config.useDynamicColor,
            onChanged: (v) => _update((c) => c.copyWith(useDynamicColor: v)),
          ),
        ],
        const LabDivider(),
        LabSwitch(
          label: '壁纸取色',
          subtitle: '从当前壁纸提取主色作为主题色（自定义主题色优先）',
          value: config.useWallpaperColor,
          onChanged: (v) => _update((c) => c.copyWith(useWallpaperColor: v)),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 壁纸（深/浅分别配置）
  // -------------------------------------------------------------------------

  Widget _wallpaperSection(BuildContext context, AppearanceConfig config) {
    final p = Palette.of(context);
    final dark = _wallpaperDark!;
    final wallpaper = config.wallpaperFor(dark: dark);
    return LabSection(
      title: '壁纸',
      subtitle: '浅色与深色分别设置；玻璃会采样壁纸做真实折射。',
      children: [
        LabChips<bool>(
          label: '编辑哪一侧',
          options: const [(false, '浅色壁纸'), (true, '深色壁纸')],
          selected: dark,
          onSelected: (v) => setState(() => _wallpaperDark = v),
        ),
        const LabDivider(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.md,
            children: [
              _wallpaperThumb(
                context,
                label: '无',
                selected: wallpaper.kind == WallpaperKind.none,
                child: Icon(
                  Icons.block_outlined,
                  color: p.textTertiary,
                  size: 22,
                ),
                onTap: () => _notifier.clearWallpaper(dark: dark),
              ),
              for (final builtin in BuiltinWallpapers.all)
                _wallpaperThumb(
                  context,
                  label: builtin.nameZh,
                  selected:
                      wallpaper.kind == WallpaperKind.builtin &&
                      wallpaper.builtinId == builtin.id,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(
                        dark ? builtin.dominantDark : builtin.dominantLight,
                      ).withValues(alpha: 0.45),
                      Color(
                        dark ? builtin.dominantDark : builtin.dominantLight,
                      ),
                    ],
                  ),
                  onTap: () => _update((c) {
                    final w = c
                        .wallpaperFor(dark: dark)
                        .copyWith(
                          kind: WallpaperKind.builtin,
                          builtinId: builtin.id,
                          path: null,
                        );
                    return dark
                        ? c.copyWith(wallpaperDark: w)
                        : c.copyWith(wallpaperLight: w);
                  }),
                ),
              _wallpaperThumb(
                context,
                label: wallpaper.kind == WallpaperKind.image ? '已选图片' : '相册图片',
                selected: wallpaper.kind == WallpaperKind.image,
                child: Icon(
                  Icons.photo_library_outlined,
                  color: p.brand,
                  size: 22,
                ),
                onTap: () async {
                  final ok = await _notifier.pickAndSetWallpaper(dark: dark);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('未选择图片（或设备不支持选图）')),
                    );
                  }
                },
              ),
            ],
          ),
        ),
        if (wallpaper.isActive) ...[
          const LabDivider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.crop_outlined, color: p.brand),
            title: Text(
              '裁剪与位置',
              style: AppType.bodySmall.copyWith(color: p.textPrimary),
            ),
            subtitle: Text(
              '手势缩放平移，调整壁纸焦点',
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => WallpaperCropPage(dark: dark)),
            ),
          ),
        ],
        const LabDivider(),
        LabSlider(
          label: '壁纸亮度',
          value: wallpaper.brightness,
          range: AppearanceRanges.wallpaperBrightness,
          format: (v) => v == 0
              ? '原样'
              : v > 0
              ? '提亮 ${(v * 100).round()}%'
              : '压暗 ${(-v * 100).round()}%',
          onChanged: wallpaper.isActive
              ? (v) => _updateWallpaper(dark, (w) => w.copyWith(brightness: v))
              : null,
        ),
        LabSlider(
          label: '壁纸模糊',
          value: wallpaper.blur,
          range: AppearanceRanges.wallpaperBlur,
          format: (v) => v.round().toString(),
          onChanged: wallpaper.isActive
              ? (v) => _updateWallpaper(dark, (w) => w.copyWith(blur: v))
              : null,
        ),
        LabSlider(
          label: '遮罩强度',
          hint: '复杂背景会自动补最低遮罩保证文字可读。',
          value: wallpaper.scrim,
          range: AppearanceRanges.wallpaperScrim,
          format: (v) => '${(v * 100).round()}%',
          onChanged: wallpaper.isActive
              ? (v) => _updateWallpaper(dark, (w) => w.copyWith(scrim: v))
              : null,
        ),
      ],
    );
  }

  void _updateWallpaper(
    bool dark,
    WallpaperConfig Function(WallpaperConfig) update,
  ) {
    _update((c) {
      final w = update(c.wallpaperFor(dark: dark));
      return dark
          ? c.copyWith(wallpaperDark: w)
          : c.copyWith(wallpaperLight: w);
    });
  }

  Widget _wallpaperThumb(
    BuildContext context, {
    required String label,
    required bool selected,
    Widget? child,
    Gradient? gradient,
    required VoidCallback onTap,
  }) {
    final p = Palette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 68,
            decoration: BoxDecoration(
              color: gradient == null ? p.surfaceAlt : null,
              gradient: gradient,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? p.brand : p.divider,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: child == null ? null : Center(child: child),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppType.caption.copyWith(
              color: selected ? p.brand : p.textSecondary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 玻璃
  // -------------------------------------------------------------------------

  Widget _glassSection(
    BuildContext context,
    AppearanceConfig config,
    AppearanceState appearance,
  ) {
    final downgraded = appearance.effectiveGlassTier != config.glassTier;
    return LabSection(
      title: '液态玻璃',
      subtitle:
          '真 Shader 折射（prism_ui）；高级参数只在「自定义」档生效，'
          '拖动高级滑杆会自动切到自定义。',
      children: [
        LabChips<GlassTier>(
          label: '玻璃档位',
          options: const [
            (GlassTier.off, '关闭'),
            (GlassTier.light, '轻量'),
            (GlassTier.standard, '标准'),
            (GlassTier.high, '极致'),
            (GlassTier.custom, '自定义'),
          ],
          selected: config.glassTier,
          onSelected: (v) => _update((c) => c.copyWith(glassTier: v)),
        ),
        if (downgraded)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: Text(
              '当前因掉帧已自动降级运行（不改变你的设置，重启恢复）。',
              style: AppType.caption.copyWith(color: AppColors.danger),
            ),
          ),
        const LabDivider(),
        LabSlider(
          label: '不透明度',
          value: config.glassOpacity,
          range: AppearanceRanges.glassOpacity,
          format: (v) => '${(v * 100).round()}%',
          onChanged: (v) => _updateGlass((c) => c.copyWith(glassOpacity: v)),
        ),
        LabSlider(
          label: '折射强度',
          value: config.refraction,
          range: AppearanceRanges.refraction,
          format: (v) => v.round().toString(),
          onChanged: (v) => _updateGlass((c) => c.copyWith(refraction: v)),
        ),
        LabSlider(
          label: '玻璃模糊',
          value: config.blur,
          range: AppearanceRanges.blur,
          format: (v) => v.toStringAsFixed(1),
          onChanged: (v) => _updateGlass((c) => c.copyWith(blur: v)),
        ),
        LabSlider(
          label: '厚度感',
          value: config.thickness,
          range: AppearanceRanges.thickness,
          format: (v) => v.round().toString(),
          onChanged: (v) => _updateGlass((c) => c.copyWith(thickness: v)),
        ),
        LabSlider(
          label: '边缘高光',
          value: config.rimHighlight,
          range: AppearanceRanges.rimHighlight,
          format: (v) => '${(v * 100).round()}%',
          onChanged: (v) => _updateGlass((c) => c.copyWith(rimHighlight: v)),
        ),
        LabSlider(
          label: '色散',
          value: config.dispersion,
          range: AppearanceRanges.dispersion,
          format: (v) => '${(v * 100).round()}%',
          onChanged: (v) => _updateGlass((c) => c.copyWith(dispersion: v)),
        ),
        LabColorSwatches(
          label: '玻璃染色',
          nullLabel: '跟随',
          colors: _brandColors,
          selected: config.tintColor,
          onSelected: (v) => _updateGlass((c) => c.copyWith(tintColor: v)),
        ),
        const LabDivider(),
        LabSlider(
          label: '阴影强度',
          hint: '以下三项在所有档位生效，不切换自定义档。',
          value: config.shadowStrength,
          range: AppearanceRanges.shadowStrength,
          format: (v) => '${(v * 100).round()}%',
          onChanged: (v) => _update((c) => c.copyWith(shadowStrength: v)),
        ),
        LabSlider(
          label: '圆角半径',
          value: config.cornerRadius,
          range: AppearanceRanges.cornerRadius,
          format: (v) => v.round().toString(),
          onChanged: (v) => _update((c) => c.copyWith(cornerRadius: v)),
        ),
        LabSlider(
          label: '按压弹簧强度',
          value: config.springStrength,
          range: AppearanceRanges.springStrength,
          format: (v) => '${(v * 100).round()}%',
          onChanged: (v) => _update((c) => c.copyWith(springStrength: v)),
        ),
        const LabDivider(),
        LabSwitch(
          label: '掉帧自动降级',
          subtitle: '持续掉帧时本次运行内降低玻璃档位，不改你的设置；关闭更跟手但可能更耗电。',
          value: config.autoDowngrade,
          onChanged: (v) => _update((c) => c.copyWith(autoDowngrade: v)),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 导航
  // -------------------------------------------------------------------------

  Widget _navSection(BuildContext context, AppearanceConfig config) {
    return LabSection(
      title: '底部导航',
      subtitle:
          '默认悬浮胶囊；悬浮 Dock 的高度由外层缩放实现，极端值下图标会被纵向拉伸；'
          '实底/紧凑栏贴边显示，宽度与边距只对悬浮 Dock 生效。',
      children: [
        LabChips<NavStyle>(
          label: '导航样式',
          options: const [
            (NavStyle.floating, '悬浮胶囊'),
            (NavStyle.standard, '实底栏'),
            (NavStyle.compact, '紧凑栏'),
          ],
          selected: config.navStyle,
          onSelected: (v) => _update((c) => c.copyWith(navStyle: v)),
        ),
        const LabDivider(),
        LabSwitch(
          label: '纯图标（隐藏标签）',
          value: config.navIconOnly,
          onChanged: (v) => _update((c) => c.copyWith(navIconOnly: v)),
        ),
        LabSlider(
          label: '导航宽度',
          hint: '仅悬浮 Dock',
          value: config.navWidthFactor,
          range: AppearanceRanges.navWidthFactor,
          format: (v) => '${(v * 100).round()}%',
          onChanged: (v) => _update((c) => c.copyWith(navWidthFactor: v)),
        ),
        LabSlider(
          label: '导航高度',
          value: config.navHeight,
          range: AppearanceRanges.navHeight,
          format: (v) => v.round().toString(),
          onChanged: (v) => _update((c) => c.copyWith(navHeight: v)),
        ),
        LabSlider(
          label: '底部边距',
          hint: '仅悬浮 Dock；小于系统安全区时以安全区为准',
          value: config.navMargin,
          range: AppearanceRanges.navMargin,
          format: (v) => v.round().toString(),
          onChanged: (v) => _update((c) => c.copyWith(navMargin: v)),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 字体与阅读
  // -------------------------------------------------------------------------

  Widget _fontSection(BuildContext context, AppearanceConfig config) {
    final fontOptions = [for (final f in FontChoice.values) (f, f.labelZh)];
    return LabSection(
      title: '字体与阅读',
      subtitle: '使用系统字体族，不打包字体文件；圆体/窄体在部分设备上可能回退默认。',
      children: [
        LabChips<FontChoice>(
          label: '英文字体',
          options: fontOptions,
          selected: config.fontEn,
          onSelected: (v) => _update((c) => c.copyWith(fontEn: v)),
        ),
        const LabDivider(),
        LabChips<FontChoice>(
          label: '中文字体',
          options: fontOptions,
          selected: config.fontZh,
          onSelected: (v) => _update((c) => c.copyWith(fontZh: v)),
        ),
        const LabDivider(),
        LabChips<FontChoice>(
          label: '单词标题字体',
          options: fontOptions,
          selected: config.fontWord,
          onSelected: (v) => _update((c) => c.copyWith(fontWord: v)),
        ),
        const LabDivider(),
        LabSlider(
          label: '字号缩放',
          value: config.fontScale,
          range: AppearanceRanges.fontScale,
          format: (v) => '${(v * 100).round()}%',
          onChanged: (v) => _update((c) => c.copyWith(fontScale: v)),
        ),
        LabSlider(
          label: '行高',
          value: config.lineHeight,
          range: AppearanceRanges.lineHeight,
          format: (v) => v.toStringAsFixed(2),
          onChanged: (v) => _update((c) => c.copyWith(lineHeight: v)),
        ),
        LabSlider(
          label: '释义间距',
          hint: '详情页词性条目之间的距离',
          value: config.definitionSpacing,
          range: AppearanceRanges.definitionSpacing,
          format: (v) => v.round().toString(),
          onChanged: (v) => _update((c) => c.copyWith(definitionSpacing: v)),
        ),
        const LabDivider(),
        LabChips<UiDensity>(
          label: '界面密度',
          options: const [
            (UiDensity.compact, '紧凑'),
            (UiDensity.standard, '标准'),
            (UiDensity.comfortable, '舒适'),
          ],
          selected: config.density,
          onSelected: (v) => _update((c) => c.copyWith(density: v)),
        ),
        const LabDivider(),
        LabChips<DetailBackground>(
          label: '详情页背景',
          options: const [
            (DetailBackground.follow, '跟随全局'),
            (DetailBackground.solid, '独立纯色'),
            (DetailBackground.wallpaper, '壁纸'),
          ],
          selected: config.detailBackground,
          onSelected: (v) => _update((c) => c.copyWith(detailBackground: v)),
        ),
        if (config.detailBackground == DetailBackground.solid)
          LabColorSwatches(
            label: '详情背景色',
            nullLabel: '表面色',
            colors: _detailBgColors,
            selected: config.detailBackgroundColor,
            onSelected: (v) =>
                _update((c) => c.copyWith(detailBackgroundColor: v)),
          ),
        const LabDivider(),
        LabChips<ReduceMotion>(
          label: '减少动态效果',
          options: const [
            (ReduceMotion.system, '跟随系统'),
            (ReduceMotion.on, '开'),
            (ReduceMotion.off, '关'),
          ],
          selected: config.reduceMotion,
          onSelected: (v) => _update((c) => c.copyWith(reduceMotion: v)),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 首页布局入口
  // -------------------------------------------------------------------------

  Widget _homeSection(BuildContext context, AppearanceConfig config) {
    final p = Palette.of(context);
    return LabSection(
      title: '首页布局',
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.dashboard_customize_outlined, color: p.brand),
          title: Text(
            '编辑首页布局',
            style: AppType.bodySmall.copyWith(color: p.textPrimary),
          ),
          subtitle: Text(
            '模块排序/显隐、快捷入口、欢迎语、默认启动页',
            style: AppType.caption.copyWith(color: p.textSecondary),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const HomeLayoutEditorPage()),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 主题分享
  // -------------------------------------------------------------------------

  Widget _shareSection(BuildContext context, AppearanceState appearance) {
    final p = Palette.of(context);
    return LabSection(
      title: '主题分享',
      subtitle:
          '主题包只含外观与首页布局，不含生词、历史等个人数据；'
          '本地壁纸图片路径不会导出。',
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.ios_share_outlined, color: p.brand),
          title: Text(
            '导出当前主题（JSON）',
            style: AppType.bodySmall.copyWith(color: p.textPrimary),
          ),
          onTap: () => _exportCurrent(context, appearance),
        ),
        const LabDivider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.file_open_outlined, color: p.brand),
          title: Text(
            '导入主题包（JSON）',
            style: AppType.bodySmall.copyWith(color: p.textPrimary),
          ),
          subtitle: Text(
            '导入后加入已保存预设，可选择立即应用',
            style: AppType.caption.copyWith(color: p.textSecondary),
          ),
          onTap: () => _importTheme(context),
        ),
        const LabDivider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(
            Icons.restart_alt_outlined,
            color: AppColors.danger,
          ),
          title: Text(
            '恢复默认外观',
            style: AppType.bodySmall.copyWith(color: AppColors.danger),
          ),
          subtitle: Text(
            '已保存的预设会保留',
            style: AppType.caption.copyWith(color: p.textSecondary),
          ),
          onTap: () => _resetDialog(context),
        ),
      ],
    );
  }

  Future<void> _exportCurrent(
    BuildContext context,
    AppearanceState appearance,
  ) async {
    final pkg = ThemePackage(
      name: appearance.activePresetName ?? '我的主题',
      author: 'Lexisle',
      config: appearance.config,
      homeLayout: appearance.homeLayout,
    );
    final json = const JsonEncoder.withIndent('  ').convert(pkg.toJson());
    await _saveOrShare(context, 'lexisle-theme.json', json);
  }

  Future<void> _exportPreset(BuildContext context, String name) async {
    final json = _notifier.exportThemePackageJson(name);
    if (json == null) return;
    await _saveOrShare(context, 'lexisle-theme-$name.json', json);
  }

  Future<void> _saveOrShare(
    BuildContext context,
    String fileName,
    String content,
  ) async {
    final ok = await PlatformFiles.saveTextFile(fileName, content);
    if (!ok) {
      final shared = await PlatformFiles.shareText(content);
      if (!shared && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存与分享均不可用（设备不支持）')));
      }
    }
  }

  Future<void> _importTheme(BuildContext context) async {
    final picked = await PlatformFiles.pickTextFile();
    if (picked == null || !context.mounted) return;
    final errors = _notifier.importThemePackageJson(picked.content);
    if (!context.mounted) return;
    if (errors.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('主题包无法导入'),
          content: Text(errors.join('\n')),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
      return;
    }
    String? name;
    try {
      name = (jsonDecode(picked.content) as Map)['name'] as String?;
    } catch (_) {
      name = null;
    }
    if (name == null || !context.mounted) return;
    final apply = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('已导入「$name」'),
        content: const Text('现在应用这个主题吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('稍后'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('立即应用'),
          ),
        ],
      ),
    );
    if (apply == true) _notifier.quickSwitchPreset(name);
  }

  Future<void> _resetDialog(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('恢复默认外观？'),
        content: const Text('主题、壁纸、玻璃、导航、字体与首页布局都会恢复默认，已保存的预设保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('恢复默认'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _notifier.resetToDefault();
  }
}

/// 壁纸裁剪编辑：手势缩放/平移 + 滑杆，保存 scale/offsetX/offsetY。
/// 预览用真实壁纸层渲染（与首页一致的缩放/焦点/遮罩效果）。
class WallpaperCropPage extends ConsumerStatefulWidget {
  const WallpaperCropPage({super.key, required this.dark});

  /// 编辑深色侧还是浅色侧壁纸。
  final bool dark;

  @override
  ConsumerState<WallpaperCropPage> createState() => _WallpaperCropPageState();
}

class _WallpaperCropPageState extends ConsumerState<WallpaperCropPage> {
  late double _scale;
  late double _offsetX;
  late double _offsetY;
  double _gestureStartScale = 1;

  @override
  void initState() {
    super.initState();
    final wallpaper = ref
        .read(appearanceConfigProvider)
        .wallpaperFor(dark: widget.dark);
    _scale = wallpaper.scale;
    _offsetX = wallpaper.offsetX;
    _offsetY = wallpaper.offsetY;
  }

  void _save() {
    ref.read(appearanceProvider.notifier).updateConfig((c) {
      final w = c
          .wallpaperFor(dark: widget.dark)
          .copyWith(scale: _scale, offsetX: _offsetX, offsetY: _offsetY);
      return widget.dark
          ? c.copyWith(wallpaperDark: w)
          : c.copyWith(wallpaperLight: w);
    });
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final config = ref.watch(appearanceConfigProvider);
    final wallpaper = config
        .wallpaperFor(dark: widget.dark)
        .copyWith(scale: _scale, offsetX: _offsetX, offsetY: _offsetY);
    final previewConfig = widget.dark
        ? config.copyWith(wallpaperDark: wallpaper)
        : config.copyWith(wallpaperLight: wallpaper);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.dark ? '裁剪深色壁纸' : '裁剪浅色壁纸'),
        actions: [
          TextButton(
            onPressed: () => setState(() {
              _scale = 1;
              _offsetX = 0;
              _offsetY = 0;
            }),
            child: const Text('重置'),
          ),
          FilledButton(onPressed: _save, child: const Text('保存')),
          const SizedBox(width: AppSpace.md),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          Text(
            '双指缩放、拖动平移，或用下方滑杆微调。',
            style: AppType.caption.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: GestureDetector(
              onScaleStart: (_) => _gestureStartScale = _scale,
              onScaleUpdate: (details) {
                final size = MediaQuery.sizeOf(context);
                setState(() {
                  _scale = (_gestureStartScale * details.scale)
                      .clamp(
                        AppearanceRanges.wallpaperScale.min,
                        AppearanceRanges.wallpaperScale.max,
                      )
                      .toDouble();
                  // 焦点偏移 -1..1：拖动距离按屏宽/屏高换算，方向与拖动一致。
                  _offsetX =
                      (_offsetX - details.focalPointDelta.dx / size.width * 2)
                          .clamp(-1, 1)
                          .toDouble();
                  _offsetY =
                      (_offsetY - details.focalPointDelta.dy / size.height * 2)
                          .clamp(-1, 1)
                          .toDouble();
                });
              },
              child: SizedBox(
                height: 460,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    WallpaperBackground(
                      config: previewConfig,
                      palette: p,
                      brightness: widget.dark
                          ? Brightness.dark
                          : Brightness.light,
                    ),
                    // 焦点十字标记，帮助对齐主体。
                    Center(
                      child: Icon(
                        Icons.center_focus_weak_outlined,
                        color: p.textPrimary.withValues(alpha: 0.55),
                        size: 28,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          LabSlider(
            label: '缩放',
            value: _scale,
            range: AppearanceRanges.wallpaperScale,
            format: (v) => '${v.toStringAsFixed(2)}×',
            onChanged: (v) => setState(() => _scale = v),
          ),
          LabSlider(
            label: '水平焦点',
            value: _offsetX,
            range: AppearanceRanges.wallpaperOffset,
            format: (v) => v.toStringAsFixed(2),
            onChanged: (v) => setState(() => _offsetX = v),
          ),
          LabSlider(
            label: '垂直焦点',
            value: _offsetY,
            range: AppearanceRanges.wallpaperOffset,
            format: (v) => v.toStringAsFixed(2),
            onChanged: (v) => setState(() => _offsetY = v),
          ),
        ],
      ),
    );
  }
}
