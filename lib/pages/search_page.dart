import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/dictionary.dart';
import '../data/quotes.dart';
import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';

/// 查词首页：问候 + 每日语录 + 每日一词 + 搜索框。
/// 开始输入后语录区让位给联想列表。
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();
  String _query = '';
  int _quoteOffset = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 6) return '夜深了';
    if (h < 12) return '早上好';
    if (h < 14) return '中午好';
    if (h < 18) return '下午好';
    return '晚上好';
  }

  Quote get _quote {
    final now = DateTime.now();
    final dayIndex =
        DateTime(now.year, now.month, now.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    return kQuotes[(dayIndex + _quoteOffset) % kQuotes.length];
  }

  void _submit(Dictionary dict) {
    final (entry, _) = dict.lookup(_query);
    if (entry != null) {
      openWord(context, ref, entry);
    }
    // 查不到时下方已展示相近建议，不弹窗。
  }

  @override
  Widget build(BuildContext context) {
    final dictAsync = ref.watch(dictionaryProvider);
    final scheme = context.colorScheme;
    return dictAsync.when(
      loading: () => const Center(child: ActivityIndicator()),
      error: (e, _) => EmptyHint('词库加载失败：$e'),
      data: (dict) {
        final searching = _query.trim().isNotEmpty;
        final suggestions = searching
            ? dict.suggest(_query)
            : const <WordEntry>[];
        final (exact, viaLemma) = searching
            ? dict.lookup(_query)
            : (null, false);
        final similar = searching && exact == null && suggestions.isEmpty
            ? dict.similar(_query)
            : const <WordEntry>[];
        return SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                child: AppSearchBar(
                  controller: _controller,
                  onChanged: (v) => setState(() => _query = v),
                  onSubmitted: () => _submit(dict),
                ),
              ),
              Expanded(
                child: searching
                    ? _results(
                        context,
                        suggestions: suggestions,
                        similar: similar,
                        viaLemma: viaLemma ? exact : null,
                      )
                    : _home(context, dict, scheme),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _home(BuildContext context, Dictionary dict, ColorScheme scheme) {
    final quote = _quote;
    final daily = dict.dailyWord(DateTime.now());
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 36, 28, 120),
      children: [
        Text(
          _greeting,
          style: AppTextStyle.largeTitle
              .of(context, emphasized: true)
              .copyWith(color: scheme.onSurface),
        ),
        const SizedBox(height: 28),
        // 语录：点一下换下一条，无显眼按钮。
        PressRegion(
          onTap: () => setState(() => _quoteOffset++),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                quote.text,
                style: AppTextStyle.title3
                    .of(context)
                    .copyWith(color: scheme.onSurface, height: 1.45),
              ),
              const SizedBox(height: 10),
              Text(
                quote.translation,
                style: AppTextStyle.subheadline
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant, height: 1.5),
              ),
              const SizedBox(height: 8),
              Text(
                '—— ${quote.author}',
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 56),
        Text(
          '每日一词',
          style: AppTextStyle.footnote
              .of(context, emphasized: true)
              .copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        PressRegion(
          onTap: () => openWord(context, ref, daily),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    daily.word,
                    style: AppTextStyle.title1
                        .of(context, emphasized: true)
                        .copyWith(color: scheme.onSurface),
                  ),
                  if (daily.phonetic != null) ...[
                    const SizedBox(width: 10),
                    Text(
                      '/${daily.phonetic}/',
                      style: AppTextStyle.subheadline
                          .of(context)
                          .copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                daily.briefSense,
                style: AppTextStyle.body
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _results(
    BuildContext context, {
    required List<WordEntry> suggestions,
    required List<WordEntry> similar,
    required WordEntry? viaLemma,
  }) {
    if (suggestions.isEmpty && similar.isEmpty) {
      return const EmptyHint('没有找到这个词，换个拼写试试');
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 120),
      children: [
        if (viaLemma != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
            child: Text(
              '“$_query” 是 ${viaLemma.word} 的变形',
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: context.colorScheme.onSurfaceVariant),
            ),
          ),
        for (final e in suggestions) WordRow(entry: e),
        if (similar.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
            child: Text(
              '你是不是想查',
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: context.colorScheme.onSurfaceVariant),
            ),
          ),
          for (final e in similar) WordRow(entry: e),
        ],
      ],
    );
  }
}
