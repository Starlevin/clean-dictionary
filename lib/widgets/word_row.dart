import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../appearance/appearance_scope.dart';
import '../design_tokens.dart';
import '../models/word_entry.dart';
import '../pages/detail_page.dart';
import '../providers/providers.dart';

/// 打开单词详情，并记入查词历史。[queryForm] 是用户原查询词形
/// （如查 cats 命中 cat 词条），详情页发音按词形本身匹配真人录音。
void openWord(
  BuildContext context,
  WidgetRef ref,
  WordEntry entry, {
  String? queryForm,
}) {
  ref.read(historyProvider.notifier).record(entry.word);
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => DetailPage(entry: entry, queryForm: queryForm),
    ),
  );
}

/// 单词行：联想 / 生词本 / 历史 / 最近查询共用。行高约 60，分割线组织。
class WordRow extends ConsumerWidget {
  const WordRow({
    super.key,
    required this.entry,
    this.trailing,
    this.showDivider = true,
    this.queryForm,
    this.compact = false,
  });

  final WordEntry entry;

  /// 原查询词形（词形还原命中时传，如 cats -> cat）。
  final String? queryForm;
  final Widget? trailing;
  final bool showDivider;

  /// 紧凑行（最近查询）：整行 52dp，词+简义一行内排。
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => openWord(context, ref, entry, queryForm: queryForm),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpace.pageMargin,
              vertical: compact ? 6 : 10,
            ),
            child: SizedBox(
              height: compact ? 40 : null,
              child: Row(
                children: [
                  if (compact) ...[
                    Flexible(
                      child: Text(
                        entry.word,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.wordInline.copyWith(
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        entry.briefSense,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.secondary.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                  ] else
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
                                  AppType.wordInline.copyWith(
                                    color: p.textPrimary,
                                  ),
                                ) ??
                                AppType.wordInline.copyWith(
                                  color: p.textPrimary,
                                ),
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
