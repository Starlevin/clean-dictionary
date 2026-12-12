import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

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

    final body = IndexedStack(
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
    );

    return switch (config.navStyle) {
      NavStyle.floating => Scaffold(
        // 浮动液态玻璃 Dock 悬在内容上方，列表从其下方滚动经过产生折射；
        // 各页列表底部已留出 Dock 高度，避免最后一行被遮住。
        body: Stack(
          children: [
            body,
            Positioned(
              left: 0,
              right: 0,
              // prism Dock 内部自带约 21dp 底部边距（与系统安全区取大者），
              // 这里用负偏移把总边距对齐到配置的 navMargin；
              // 安全区更大时实际边距会相应变大（无法小于安全区）。
              bottom: config.navMargin - 21,
              child: _floatingDock(context, config),
            ),
          ],
        ),
      ),
      NavStyle.standard || NavStyle.compact => Scaffold(
        body: body,
        bottomNavigationBar: _bottomBar(context, config, appearance),
      ),
    };
  }

  /// 悬浮 Dock：prism NavigationDock 本身不暴露宽度/高度/纯图标参数，
  /// 用外层约束适配：
  /// - 宽度：FractionallySizedBox 按 navWidthFactor 收窄（Dock 居中）；
  /// - 高度：Transform 纵向缩放对齐 navHeight（Dock 本体约 62dp，
  ///   极端值下图标/标签会被纵向拉伸或压扁，外观实验室有说明）；
  /// - 纯图标：标签传空字符串隐藏文字（Dock 高度不变）。
  Widget _floatingDock(BuildContext context, AppearanceConfig config) {
    return Transform.scale(
      scaleY: (config.navHeight / 62).clamp(0.75, 1.45).toDouble(),
      alignment: Alignment.bottomCenter,
      child: FractionallySizedBox(
        widthFactor: config.navWidthFactor.clamp(0.5, 1.0).toDouble(),
        child: prism.NavigationDock(
          selectedIndex: _tab,
          onSelected: _select,
          destinations: [
            prism.NavigationDockDestination(
              glyph: DockGlyphs.search,
              label: config.navIconOnly ? '' : '查词',
            ),
            prism.NavigationDockDestination(
              glyph: DockGlyphs.bookmark,
              label: config.navIconOnly ? '' : '生词本',
            ),
            prism.NavigationDockDestination(
              glyph: DockGlyphs.history,
              label: config.navIconOnly ? '' : '历史',
            ),
          ],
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
