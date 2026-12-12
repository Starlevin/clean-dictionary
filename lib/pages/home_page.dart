import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../providers/providers.dart';
import '../theme.dart';
import '../widgets/word_row.dart';
import 'search_page.dart';
import 'settings_section.dart';
import 'word_list_page.dart';

/// 应用外壳：纯黑/纯白底 + 三个 tab + 底部文字 tab 栏（选中带下划线）。
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ColoredBox(
      color: p.background,
      child: Column(
        children: [
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                SearchPage(onOpenTab: (i) => setState(() => _tab = i)),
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
          _textTabBar(context),
        ],
      ),
    );
  }

  /// 底部文字 tab：查词 / 生词本 / 历史，选中项白字 + 短下划线。
  Widget _textTabBar(BuildContext context) {
    final p = AppPalette.of(context);
    const labels = ['查词', '生词本', '历史'];
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 8),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: PressRegion(
                  onTap: () => setState(() => _tab = i),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: _tab == i
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: _tab == i ? p.text : p.subtext,
                        ),
                      ),
                      const SizedBox(height: 6),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: _tab == i ? 22 : 0,
                        height: 3,
                        decoration: BoxDecoration(
                          color: p.text,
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
  }
}

/// 历史 tab：查词记录 + 设置区。
class _HistoryTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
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
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: p.text,
                    ),
                  ),
                ),
                PressRegion(
                  onTap: () => ref.read(historyProvider.notifier).clear(),
                  child: Text(
                    '清空',
                    style: TextStyle(fontSize: 15, color: p.accent),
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
