import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../providers/providers.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../widgets/components.dart';
import '../widgets/glass.dart';
import 'search_page.dart';
import 'word_list_page.dart';

/// 应用外壳：查词 / 生词本 / 历史三 tab，浮动液态玻璃 Dock（prism_ui）。
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      // 浮动液态玻璃 Dock 悬在内容上方，列表从其下方滚动经过产生折射；
      // 各页列表底部已留出 Dock 高度，避免最后一行被遮住。
      body: Stack(
        children: [
          IndexedStack(
            index: _tab,
            children: [
              SearchPage(onOpenTab: (i) => setState(() => _tab = i)),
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
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: prism.NavigationDock(
              selectedIndex: _tab,
              onSelected: (i) => setState(() => _tab = i),
              destinations: const [
                prism.NavigationDockDestination(
                  glyph: DockGlyphs.search,
                  label: '查词',
                ),
                prism.NavigationDockDestination(
                  glyph: DockGlyphs.bookmark,
                  label: '生词本',
                ),
                prism.NavigationDockDestination(
                  glyph: DockGlyphs.history,
                  label: '历史',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
