import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/import_export.dart';
import '../data/platform_files.dart';
import '../design_tokens.dart';
import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';
import '../widgets/word_row.dart';

/// 生词本 / 历史共用列表页（按单词名从词库还原词条）。
class WordListPage extends ConsumerWidget {
  const WordListPage({
    super.key,
    required this.title,
    required this.words,
    required this.emptyIcon,
    required this.emptyText,
    this.onClear,
    this.trailingBuilder,
    this.showExport = false,
  });

  final String title;
  final AsyncValue<List<String>> words;
  final IconData emptyIcon;
  final String emptyText;
  final VoidCallback? onClear;

  /// 每行右侧操作（移出生词本 / 删除单条历史）。
  final Widget Function(BuildContext context, WidgetRef ref, WordEntry entry)?
  trailingBuilder;

  /// 生词本导出菜单（CSV / TXT）。
  final bool showExport;

  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    String format,
  ) async {
    final dict = ref.read(dictionaryProvider).value;
    final list = words.value ?? const <String>[];
    if (dict == null || list.isEmpty) return;
    final entries = <WordEntry>[
      for (final w in list)
        if (dict.lookup(w).$1 != null) dict.lookup(w).$1!,
    ];
    final content = format == 'csv'
        ? exportFavoritesCsv(entries)
        : exportFavoritesTxt(entries);
    final ok = await PlatformFiles.saveTextFile(
      'lexisle-favorites.$format',
      content,
    );
    if (!ok) await PlatformFiles.shareText(content);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final dict = ref.watch(dictionaryProvider).value;
    return Scaffold(
      // 外层 HomePage Scaffold 已处理键盘 inset，避免双重扣高。
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (showExport)
            PopupMenuButton<String>(
              icon: const Icon(Icons.ios_share_outlined),
              tooltip: '导出生词本',
              onSelected: (format) => _export(context, ref, format),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'csv', child: Text('导出 CSV')),
                PopupMenuItem(value: 'txt', child: Text('导出 TXT')),
              ],
            ),
          if (onClear != null)
            TextButton(
              onPressed: onClear,
              style: TextButton.styleFrom(foregroundColor: p.brand),
              child: const Text('清空'),
            ),
        ],
      ),
      body: words.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: EmptyState(icon: Icons.error_outline, text: '读取失败，请重试'),
        ),
        data: (list) {
          if (dict == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final entries = <WordEntry>[
            for (final w in list)
              if (dict.lookup(w).$1 != null) dict.lookup(w).$1!,
          ];
          if (entries.isEmpty) {
            return Center(
              child: EmptyState(icon: emptyIcon, text: emptyText),
            );
          }
          return ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpace.pageMargin,
              AppSpace.sm,
              AppSpace.pageMargin,
              MediaQuery.paddingOf(context).bottom + AppSpace.xl,
            ),
            children: [
              Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < entries.length; i++)
                      WordRow(
                        entry: entries[i],
                        showDivider: i < entries.length - 1,
                        trailing: trailingBuilder?.call(
                          context,
                          ref,
                          entries[i],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
