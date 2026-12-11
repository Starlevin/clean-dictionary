import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';

/// 单词详情：中文释义优先，英英折叠，在线例句/同义词静默补充。
class DetailPage extends ConsumerStatefulWidget {
  const DetailPage({super.key, required this.entry});

  final WordEntry entry;

  @override
  ConsumerState<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends ConsumerState<DetailPage> {
  bool _showEnglish = false;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final scheme = context.colorScheme;
    final favorites = ref.watch(favoritesProvider).value ?? const [];
    final isFavorite = favorites.contains(entry.word);
    final preferUk = ref.watch(preferUkProvider).value ?? false;
    final online = ref.watch(onlineEntryProvider(entry.word)).value;

    return PrismScaffold(
      bar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: AppBar(
          leading: AppIconButton(
            glyph: AppGlyphs.back,
            tooltip: '返回',
            onPressed: () => Navigator.of(context).pop(),
          ),
          actions: [
            AppIconButton(
              glyph: AppGlyphs.star,
              tooltip: isFavorite ? '移出生词本' : '加入生词本',
              selected: isFavorite,
              onPressed: () =>
                  ref.read(favoritesProvider.notifier).toggle(entry.word),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(28, 8, 28, 64),
        children: [
          Text(
            entry.word,
            style: AppTextStyle.display
                .of(context, emphasized: true)
                .copyWith(color: scheme.onSurface),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (entry.phonetic != null)
                Text(
                  '/${entry.phonetic}/',
                  style: AppTextStyle.body
                      .of(context)
                      .copyWith(color: scheme.onSurfaceVariant),
                ),
              const SizedBox(width: 8),
              AppIconButton(
                glyph: AppGlyphs.speaker,
                tooltip: preferUk ? '英音发音' : '美音发音',
                onPressed: () => ref
                    .read(pronouncerProvider)
                    .speak(entry.word, preferUk: preferUk, online: online),
              ),
              Text(
                preferUk ? '英音' : '美音',
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          if (entry.tagLabels.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final label in entry.tagLabels) Chip(label: label),
              ],
            ),
          ],
          const SizedBox(height: 28),
          // 中文释义，按词性分组
          for (final (pos, senses) in entry.senseGroups) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 52,
                  child: Text(
                    pos.isEmpty ? '' : '$pos.',
                    style: AppTextStyle.body
                        .of(context, emphasized: true)
                        .copyWith(color: scheme.primary),
                  ),
                ),
                Expanded(
                  child: Text(
                    senses.join('；'),
                    style: AppTextStyle.body
                        .of(context)
                        .copyWith(color: scheme.onSurface, height: 1.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          if (entry.exchangeForms.isNotEmpty) ...[
            const SizedBox(height: 12),
            _sectionTitle(context, '词形变化'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                for (final (name, form) in entry.exchangeForms)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$name ',
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: scheme.onSurfaceVariant),
                        ),
                        TextSpan(
                          text: form,
                          style: AppTextStyle.subheadline
                              .of(context)
                              .copyWith(color: scheme.onSurface),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (online != null && online.examples.isNotEmpty) ...[
            const SizedBox(height: 32),
            _sectionTitle(context, '例句'),
            const SizedBox(height: 10),
            for (final example in online.examples) ...[
              Text(
                example,
                style: AppTextStyle.body
                    .of(context)
                    .copyWith(color: scheme.onSurface, height: 1.5),
              ),
              const SizedBox(height: 10),
            ],
          ],
          if (online != null && online.synonyms.isNotEmpty) ...[
            const SizedBox(height: 22),
            _sectionTitle(context, '同义词'),
            const SizedBox(height: 10),
            _synonyms(context, online.synonyms),
          ],
          if (entry.definition != null) ...[
            const SizedBox(height: 32),
            PressRegion(
              onTap: () => setState(() => _showEnglish = !_showEnglish),
              child: Row(
                children: [
                  _sectionTitle(context, '英英释义'),
                  const SizedBox(width: 6),
                  Text(
                    _showEnglish ? '收起' : '展开',
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: scheme.primary),
                  ),
                ],
              ),
            ),
            if (_showEnglish) ...[
              const SizedBox(height: 10),
              Text(
                entry.definition!,
                style: AppTextStyle.subheadline
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant, height: 1.55),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Text(
      text,
      style: AppTextStyle.footnote
          .of(context, emphasized: true)
          .copyWith(color: context.colorScheme.onSurfaceVariant),
    );
  }

  Widget _synonyms(BuildContext context, List<String> synonyms) {
    final dict = ref.watch(dictionaryProvider).value;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in synonyms)
          Chip(
            label: s,
            onPressed: () {
              final (target, _) = dict?.lookup(s) ?? (null, false);
              if (target != null) openWord(context, ref, target);
            },
          ),
      ],
    );
  }
}
