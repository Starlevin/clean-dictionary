import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../providers/providers.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';

/// 汉英结果页：详情顶部输入中文提交时落到这里（与首页汉英
/// 实时列表同一数据源与排序）：CC-CEDICT 完整索引优先
/// （同形多义全列，如苹果=apple 水果 / Apple 公司），
/// 其次 ECDICT 中文释义反查的英文词条。查不到明确提示，
/// 不拿旧词条义项冒充新结果。
class ChineseResultsPage extends ConsumerWidget {
  const ChineseResultsPage({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final q = query.trim();
    final dict = ref.watch(dictionaryProvider).value;
    final cedict = ref.watch(cedictProvider).value;
    final cedictHits = cedict?.search(q) ?? const [];
    final hits = dict?.searchChinese(q) ?? const [];
    final loading = dict == null || cedict == null;

    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.md,
        AppSpace.pageMargin,
        AppSpace.sm,
      ),
      child: Text(
        text,
        style: AppType.caption.copyWith(
          color: p.textTertiary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.pageMargin,
                AppSpace.sm,
                AppSpace.pageMargin,
                0,
              ),
              child: Row(
                children: [
                  GlassIconButton(
                    icon: Icons.arrow_back,
                    tooltip: '返回',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Text(
                      '$q · 中 → 英',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: EdgeInsets.only(
                        top: AppSpace.sm,
                        bottom:
                            MediaQuery.paddingOf(context).bottom + AppSpace.xl,
                      ),
                      children: [
                        if (cedictHits.isEmpty && hits.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 48,
                              horizontal: 32,
                            ),
                            child: Text(
                              '词库中没有「$q」对应的英文词',
                              textAlign: TextAlign.center,
                              style: AppType.secondary.copyWith(
                                color: p.textSecondary,
                                height: 1.6,
                              ),
                            ),
                          ),
                        if (cedictHits.isNotEmpty) ...[
                          header('汉英 · CC-CEDICT'),
                          for (final e in cedictHits)
                            ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: AppSpace.pageMargin,
                                vertical: 2,
                              ),
                              title: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: e.simplified,
                                      style: AppType.body.copyWith(
                                        color: p.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (e.traditional != e.simplified)
                                      TextSpan(
                                        text: '（${e.traditional}）',
                                        style: AppType.secondary.copyWith(
                                          color: p.textTertiary,
                                        ),
                                      ),
                                    TextSpan(
                                      text: '  ${e.pinyinMarks}',
                                      style: AppType.secondary.copyWith(
                                        color: p.brand,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              subtitle: Text(
                                e.senses,
                                style: AppType.secondary.copyWith(
                                  color: p.textSecondary,
                                ),
                              ),
                              onTap: () {
                                final first = e.senses
                                    .split(RegExp(r'[;,(]'))
                                    .first
                                    .trim()
                                    .toLowerCase();
                                final (target, _) = dict.lookup(first);
                                if (target != null) {
                                  openWord(context, ref, target);
                                }
                              },
                            ),
                        ],
                        if (hits.isNotEmpty) ...[
                          header('英文词条 · ECDICT 释义反查'),
                          for (final e in hits) WordRow(entry: e),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
