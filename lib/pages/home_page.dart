import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../providers/providers.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';
import 'search_page.dart';
import 'settings_section.dart';
import 'word_list_page.dart';

/// 应用外壳：淡色晕背景 + 三个 tab + 悬浮玻璃 dock。
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF14181F), Color(0xFF101318)]
              : const [Color(0xFFFBF9F4), Color(0xFFF4F6F8)],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _tab,
              children: [
                const SearchPage(),
                WordListPage(
                  title: '生词本',
                  words: ref.watch(favoritesProvider),
                  emptyText: '还没有生词\n查词时点星标就能收进来',
                  removable: true,
                ),
                _HistoryTab(),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Center(
                  child: AppDock(
                    selectedIndex: _tab,
                    onSelected: (i) => setState(() => _tab = i),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 历史 tab：查词记录 + 设置区。
class _HistoryTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final history = ref.watch(historyProvider);
    final dict = ref.watch(dictionaryProvider).value;
    return SafeArea(
      bottom: false,
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '历史',
                    style: AppTextStyle.largeTitle
                        .of(context, emphasized: true)
                        .copyWith(color: scheme.onSurface),
                  ),
                ),
                PressRegion(
                  onTap: () => ref.read(historyProvider.notifier).clear(),
                  child: Text(
                    '清空',
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: scheme.primary),
                  ),
                ),
              ],
            ),
          ),
          history.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: ActivityIndicator()),
            ),
            error: (e, _) => EmptyHint('读取失败：$e'),
            data: (list) {
              if (list.isEmpty || dict == null) {
                return const EmptyHint('还没有查词记录');
              }
              return Column(
                children: [
                  for (final w in list)
                    if (dict.lookup(w).$1 != null)
                      WordRow(entry: dict.lookup(w).$1!),
                ],
              );
            },
          ),
          const SettingsSection(),
        ],
      ),
    );
  }
}
