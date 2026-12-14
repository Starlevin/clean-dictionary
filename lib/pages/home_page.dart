import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../appearance/appearance_scope.dart';
import '../design_tokens.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';
import '../widgets/glass.dart';
import 'search_page.dart';
import 'word_list_page.dart';

/// 应用外壳：查词 / 生词本 / 历史三 tab。
/// 导航形态由外观配置 navStyle 决定：
/// - floating：prism 液态玻璃 Dock 悬浮在内容上方；
/// - standard：底部实底导航栏（玻璃档位开启时为玻璃材质）；
/// - compact：紧凑底栏（更矮、只显示选中项标签）。
/// 启动默认 tab 由 HomeLayoutConfig.defaultTab 决定。
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  int _tab = 0;

  /// 用户手动切过 tab 后，不再用 defaultTab 覆盖。
  bool _tabTouched = false;
  bool _defaultTabApplied = false;

  void _select(int i) => setState(() {
    _tab = i;
    _tabTouched = true;
  });

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final appearance = ref.watch(appearanceStateProvider);
    final config = appearance.config;

    // 外观配置异步加载完成后，首次应用 defaultTab（用户已手动切换则跳过）。
    if (!_defaultTabApplied && ref.watch(appearanceProvider).hasValue) {
      _defaultTabApplied = true;
      if (!_tabTouched) {
        final initial = appearance.homeLayout.defaultTab.clamp(0, 2);
        if (initial != _tab) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_tabTouched) setState(() => _tab = initial);
          });
        }
      }
    }

    // 列表底部留白契约（0.11.3 玻璃修复）：玻璃导航悬在内容
    // 上方，滚动内容必须能从其下方经过，prism 采样层才采得到
    // 变化的背景做折射。此前 body 被 Padding 扣掉 Dock 高度、
    // 标准底栏由 Scaffold 预留，导航背后只有静态壁纸，滚动
    // 四次停帧像素完全相同、折射参数看不出变化。现在内容全高
    // 滚动，导航高度+边距+安全区经 MediaQuery.padding.bottom
    // 下发，各列表底部留白扣掉后滚到底最后一行完整露出。
    // 玻璃关闭（实底栏）时仍由 Scaffold 预留，不遮内容。
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final glassOn = appearance.effectiveGlassTier != GlassTier.off;
    final barHeight = appearance.homeLayout.preset == HomePreset.classic &&
            config.navStyle != NavStyle.compact
        ? 58.0
        : config.navStyle == NavStyle.compact
        ? config.navHeight.clamp(48, 64).toDouble()
        : config.navHeight;
    final navInset = switch (config.navStyle) {
      NavStyle.floating => config.navHeight + config.navMargin + safeBottom,
      NavStyle.standard || NavStyle.compact =>
        glassOn ? barHeight + safeBottom : safeBottom,
    };
    final media = MediaQuery.of(context);
    final body = MediaQuery(
      data: media.copyWith(padding: media.padding.copyWith(bottom: navInset)),
      child: IndexedStack(
        index: _tab,
        children: [
          SearchPage(onOpenTab: _select),
          WordListPage(
            title: '生词本',
            words: ref.watch(favoritesProvider),
            emptyIcon: Icons.bookmark_border,
            emptyText: '还没有生词\n查词时点书签就能收进来',
            showExport: true,
            trailingBuilder: (context, ref, entry) => AppIconButton(
              icon: Icons.bookmark,
              tooltip: '移出生词本',
              color: p.brand,
              onPressed: () =>
                  ref.read(favoritesProvider.notifier).toggle(entry.word),
            ),
          ),
          WordListPage(
            title: '历史',
            words: ref.watch(historyProvider),
            emptyIcon: Icons.history,
            emptyText: '还没有查词记录',
            onClear: () => ref.read(historyProvider.notifier).clear(),
            trailingBuilder: (context, ref, entry) => AppIconButton(
              icon: Icons.close,
              tooltip: '删除这条历史',
              color: p.textTertiary,
              onPressed: () =>
                  ref.read(historyProvider.notifier).remove(entry.word),
            ),
          ),
        ],
      ),
    );

    return switch (config.navStyle) {
      NavStyle.floating => Scaffold(
        // 浮动液态玻璃 Dock 悬在内容上方，列表从其下方滚动经过
        // 产生折射；列表底部留白已扣 Dock 高度+边距+安全区，
        // 滚到底最后一行完整露出。
        body: Stack(
          children: [
            body,
            Positioned(
              left: 0,
              right: 0,
              bottom: config.navMargin + safeBottom,
              child: _floatingDock(context, config),
            ),
          ],
        ),
      ),
      NavStyle.standard || NavStyle.compact => Scaffold(
        // 玻璃开启时 extendBody：内容滚到玻璃底栏下方被采样折射；
        // 关闭时实底栏预留高度，不遮内容。
        extendBody: glassOn,
        body: body,
        bottomNavigationBar: _bottomBar(context, config, appearance),
      ),
    };
  }

  /// 悬浮 Dock：自有液态玻璃胶囊（GlassSurface -> prism 真
  /// Shader），外观实验室的折射/模糊/不透明度参数真实作用于
  /// 导航。此前用 prism NavigationDock，其样式为库内固定
  /// LiquidGlassStyle.pill，折射滑杆 0->138 对导航毫无作用；
  /// 且 body 被 Padding 扣高，背后只有静态壁纸。选中项为
  /// 冰蓝点亮的滑动指示 pill，标签可关（纯图标）。
  Widget _floatingDock(BuildContext context, AppearanceConfig config) {
    final p = Palette.of(context);
    const items = [
      (Icons.search, '查词'),
      (Icons.bookmark_border, '生词本'),
      (Icons.history, '历史'),
    ];
    return FractionallySizedBox(
      widthFactor: config.navWidthFactor.clamp(0.5, 1.0).toDouble(),
      child: GlassSurface(
        key: const ValueKey('floating-glass-dock'),
        thick: true,
        borderRadius: BorderRadius.circular(config.navHeight / 2),
        child: SizedBox(
          height: config.navHeight.clamp(52, 80).toDouble(),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _select(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _tab == i
                            ? p.brand.withValues(alpha: 0.22)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(
                          config.navHeight / 2,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            items[i].$1,
                            size: 22,
                            color: _tab == i ? p.brand : p.textSecondary,
                          ),
                          if (!config.navIconOnly)
                            Text(
                              items[i].$2,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: _tab == i
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: _tab == i
                                    ? p.textPrimary
                                    : p.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 实底 / 紧凑底栏。standard 玻璃档位开启时用液态玻璃材质，
  /// 关闭时实底 + 顶部分割线；compact 更矮且只显示选中标签
  /// （纯图标开关开启时全部隐藏）。
  Widget _bottomBar(
    BuildContext context,
    AppearanceConfig config,
    AppearanceState appearance,
  ) {
    final p = Palette.of(context);
    final compact = config.navStyle == NavStyle.compact;
    final glass = appearance.effectiveGlassTier != GlassTier.off;
    // 经典预设：有道式纯文字 tab（选中加粗 + 短下划线），玻璃材质底。
    if (appearance.homeLayout.preset == HomePreset.classic && !compact) {
      const labels = ['首页', '生词本', '历史'];
      final row = SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _select(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          labels[i],
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: _tab == i
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: _tab == i ? p.textPrimary : p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          width: _tab == i ? 22 : 0,
                          height: 3,
                          decoration: BoxDecoration(
                            color: p.brand,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      if (glass) {
        return GlassSurface(
          thick: true,
          borderRadius: BorderRadius.zero,
          child: row,
        );
      }
      return DecoratedBox(
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(top: BorderSide(color: p.divider)),
        ),
        child: row,
      );
    }
    final bar = NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: _select,
      height: compact
          ? config.navHeight.clamp(48, 64).toDouble()
          : config.navHeight,
      backgroundColor: glass ? Colors.transparent : p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelBehavior: config.navIconOnly
          ? NavigationDestinationLabelBehavior.alwaysHide
          : compact
          ? NavigationDestinationLabelBehavior.onlyShowSelected
          : NavigationDestinationLabelBehavior.alwaysShow,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.search_outlined),
          selectedIcon: Icon(Icons.search),
          label: '查词',
        ),
        NavigationDestination(
          icon: Icon(Icons.bookmark_border),
          selectedIcon: Icon(Icons.bookmark),
          label: '生词本',
        ),
        NavigationDestination(
          icon: Icon(Icons.history),
          selectedIcon: Icon(Icons.history),
          label: '历史',
        ),
      ],
    );
    if (glass) {
      return GlassSurface(
        thick: true,
        borderRadius: BorderRadius.zero,
        child: SafeArea(top: false, child: bar),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.divider)),
      ),
      child: SafeArea(top: false, child: bar),
    );
  }
}

/// 供外观实验室预览复用的导航小样（与真实导航同源参数）。
class NavPreview extends StatelessWidget {
  const NavPreview({super.key, required this.config});

  final AppearanceConfig config;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final scope = AppearanceScope.maybeOf(context);
    final glass =
        (scope?.effectiveGlassTier ?? config.glassTier) != GlassTier.off;
    const items = [
      (Icons.search, '查词'),
      (Icons.bookmark_border, '生词本'),
      (Icons.history, '历史'),
    ];
    Widget row({required bool compact}) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        for (var i = 0; i < items.length; i++)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                items[i].$1,
                size: compact ? 20 : 22,
                color: i == 0 ? p.brand : p.textSecondary,
              ),
              if (!config.navIconOnly && (!compact || i == 0)) ...[
                const SizedBox(height: 2),
                Text(
                  items[i].$2,
                  style: TextStyle(
                    fontSize: 10,
                    color: i == 0 ? p.brand : p.textSecondary,
                  ),
                ),
              ],
            ],
          ),
      ],
    );
    return switch (config.navStyle) {
      NavStyle.floating => FractionallySizedBox(
        widthFactor: config.navWidthFactor.clamp(0.5, 1.0).toDouble(),
        child: GlassSurface(
          borderRadius: BorderRadius.circular(config.navHeight / 2),
          child: SizedBox(
            height: config.navHeight.clamp(48, 72).toDouble(),
            child: row(compact: false),
          ),
        ),
      ),
      NavStyle.standard => Container(
        height: config.navHeight.clamp(48, 80).toDouble(),
        decoration: BoxDecoration(
          color: glass ? p.surface.withValues(alpha: 0.72) : p.surface,
          border: Border(top: BorderSide(color: p.divider)),
        ),
        child: row(compact: false),
      ),
      NavStyle.compact => Container(
        height: config.navHeight.clamp(48, 64).toDouble(),
        decoration: BoxDecoration(
          color: glass ? p.surface.withValues(alpha: 0.72) : p.surface,
          border: Border(top: BorderSide(color: p.divider)),
        ),
        child: row(compact: true),
      ),
    };
  }
}
