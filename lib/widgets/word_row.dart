import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../appearance/appearance_scope.dart';
import '../design_tokens.dart';
import '../models/word_entry.dart';
import '../pages/detail_page.dart';
import '../providers/providers.dart';

/// 打开单词详情，并记入查词历史。
void openWord(BuildContext context, WidgetRef ref, WordEntry entry) {
  ref.read(historyProvider.notifier).record(entry.word);
  Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => DetailPage(entry: entry)));
}

/// 单词行：联想 / 生词本 / 历史 / 最近查询共用。行高约 60，分割线组织。
class WordRow extends ConsumerWidget {
  const WordRow({
    super.key,
    required this.entry,
    this.trailing,
    this.showDivider = true,
  });

  final WordEntry entry;
  final Widget? trailing;
  final bool showDivider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => openWord(context, ref, entry),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.pageMargin,
              vertical: 10,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.word,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            AppearanceScope.maybeOf(context)?.wordStyle(
                              AppType.wordInline.copyWith(color: p.textPrimary),
                            ) ??
                            AppType.wordInline.copyWith(color: p.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.briefSense,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.secondary.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
        if (showDivider)
          Padding(
            padding: const EdgeInsets.only(left: AppSpace.pageMargin),
            child: Divider(height: 1, color: p.divider),
          ),
      ],
    );
  }
}
