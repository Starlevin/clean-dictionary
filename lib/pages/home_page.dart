import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';
import 'search_page.dart';
import 'word_list_page.dart';

/// 应用外壳：查词 / 生词本 / 历史三 tab，线性图标 + 文字标签底导航。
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
      body: IndexedStack(
        index: _tab,
        children: [
          SearchPage(onOpenTab: (i) => setState(() => _tab = i)),
          WordListPage(
            title: '生词本',
            words: ref.watch(favoritesProvider),
            emptyIcon: Icons.bookmark_border,
            emptyText: '还没有生词\n查词时点书签就能收进来',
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
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.divider)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.search),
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
        ),
      ),
    );
  }
}
