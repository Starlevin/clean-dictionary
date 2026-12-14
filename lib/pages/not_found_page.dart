import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../providers/providers.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';

/// 未命中状态页（0.11.4）：详情顶部查不到时落到这里，
/// 明确展示与新查询关联的未命中状态，不在旧词条上只弹两秒
/// 提示让旧义伪装新结果。近拼建议与新查询绑定、点按直达。
class NotFoundPage extends ConsumerWidget {
  const NotFoundPage({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final q = query.trim();
    final dict = ref.watch(dictionaryProvider).value;
    final similar = dict?.similar(q.toLowerCase()) ?? const [];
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
                      '未收录',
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
              child: ListView(
                padding: EdgeInsets.only(
                  top: AppSpace.lg,
                  bottom: MediaQuery.paddingOf(context).bottom + AppSpace.xl,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.pageMargin,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.search_off_outlined,
                          size: 36,
                          color: p.textTertiary,
                        ),
                        const SizedBox(height: AppSpace.md),
                        Text(
                          '离线词库未收录「$q」',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Text(
                          '这不是上一词条的结果。请检查拼写，或从下方近拼建议里选一个。',
                          style: AppType.secondary.copyWith(
                            color: p.textSecondary,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (similar.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.pageMargin,
                        AppSpace.xl,
                        AppSpace.pageMargin,
                        AppSpace.sm,
                      ),
                      child: Text(
                        '你是不是想查：',
                        style: AppType.caption.copyWith(
                          color: p.textTertiary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    for (final e in similar) WordRow(entry: e),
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
