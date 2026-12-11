import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';

/// 生词本 / 历史共用列表页（按单词名从词库还原词条）。
class WordListPage extends ConsumerWidget {
  const WordListPage({
    super.key,
    required this.title,
    required this.words,
    required this.emptyText,
    this.onClear,
    this.removable = false,
  });

  final String title;
  final AsyncValue<List<String>> words;
  final String emptyText;
  final VoidCallback? onClear;

  /// 生词本里每行可移除。
  final bool removable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dict = ref.watch(dictionaryProvider).value;
    final scheme = context.colorScheme;
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyle.largeTitle
                        .of(context, emphasized: true)
                        .copyWith(color: scheme.onSurface),
                  ),
                ),
                if (onClear != null)
                  PressRegion(
                    onTap: onClear,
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
          Expanded(
            child: words.when(
              loading: () => const Center(child: ActivityIndicator()),
              error: (e, _) => EmptyHint('读取失败：$e'),
              data: (list) {
                if (list.isEmpty || dict == null) return EmptyHint(emptyText);
                final entries = <WordEntry>[
                  for (final w in list)
                    if (dict.lookup(w).$1 != null) dict.lookup(w).$1!,
                ];
                return ListView(
                  padding: const EdgeInsets.only(bottom: 120),
                  children: [
                    for (final e in entries)
                      WordRow(
                        entry: e,
                        trailing: removable
                            ? AppIconButton(
                                glyph: AppGlyphs.star,
                                selected: true,
                                tooltip: '移出生词本',
                                onPressed: () => ref
                                    .read(favoritesProvider.notifier)
                                    .toggle(e.word),
                              )
                            : null,
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
