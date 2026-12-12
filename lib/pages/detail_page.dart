import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';

/// 单词详情：中文释义优先，英英折叠，在线例句/同义词静默补充。
/// 顶部自己排（安全区 + 返回/收藏一行），大标题完整显示不裁切。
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
    final p = AppPalette.of(context);
    final favorites = ref.watch(favoritesProvider).value ?? const [];
    final isFavorite = favorites.contains(entry.word);
    final preferUk = ref.watch(preferUkProvider).value ?? false;
    final online = ref.watch(onlineEntryProvider(entry.word)).value;

    return ColoredBox(
      color: p.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 顶栏：返回（左）/ 收藏星标（右），与标题、音标互不重叠。
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  _headerButton(
                    context,
                    glyph: AppGlyphs.back,
                    tooltip: '返回',
                    color: p.text,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  _headerButton(
                    context,
                    glyph: AppGlyphs.star,
                    tooltip: isFavorite ? '移出生词本' : '加入生词本',
                    color: isFavorite ? p.accent : p.text,
                    onTap: () =>
                        ref.read(favoritesProvider.notifier).toggle(entry.word),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 64),
                children: [
                  Text(
                    entry.word,
                    style: TextStyle(
                      fontSize: 44,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      color: p.text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 音标 + 发音按钮 + 英音/美音标识一行排清。
                  Row(
                    children: [
                      if (entry.phonetic != null)
                        Text(
                          '/${entry.phonetic}/',
                          style: TextStyle(fontSize: 17, color: p.subtext),
                        ),
                      const SizedBox(width: 6),
                      _headerButton(
                        context,
                        glyph: AppGlyphs.speaker,
                        tooltip: preferUk ? '英音发音' : '美音发音',
                        color: p.text,
                        onTap: () => ref
                            .read(pronouncerProvider)
                            .speak(
                              entry.word,
                              preferUk: preferUk,
                              online: online,
                            ),
                      ),
                      Text(
                        preferUk ? '英音' : '美音',
                        style: TextStyle(fontSize: 14, color: p.subtext),
                      ),
                    ],
                  ),
                  if (entry.tagLabels.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final label in entry.tagLabels)
                          _capsule(context, label),
                      ],
                    ),
                  ],
                  const SizedBox(height: 30),
                  // 中文释义，按词性分组，词性蓝色标注。
                  for (final (pos, senses) in entry.senseGroups) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 56,
                          child: Text(
                            pos.isEmpty ? '' : '$pos.',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                              color: p.accent,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            senses.join('；'),
                            style: TextStyle(
                              fontSize: 17,
                              height: 1.5,
                              color: p.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (entry.exchangeForms.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _sectionTitle(context, '词形变化'),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 22,
                      runSpacing: 10,
                      children: [
                        for (final (name, form) in entry.exchangeForms)
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '$name ',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: p.subtext,
                                  ),
                                ),
                                TextSpan(
                                  text: form,
                                  style: TextStyle(fontSize: 15, color: p.text),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (online != null && online.examples.isNotEmpty) ...[
                    const SizedBox(height: 36),
                    _sectionTitle(context, '例句'),
                    const SizedBox(height: 14),
                    for (final example in online.examples) ...[
                      Text(
                        example,
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.55,
                          color: p.text,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ],
                  if (online != null && online.synonyms.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    _sectionTitle(context, '同义词'),
                    const SizedBox(height: 14),
                    _synonyms(context, online.synonyms),
                  ],
                  if (entry.definition != null) ...[
                    const SizedBox(height: 36),
                    PressRegion(
                      onTap: () => setState(() => _showEnglish = !_showEnglish),
                      child: Row(
                        children: [
                          _sectionTitle(context, '英英释义'),
                          const SizedBox(width: 8),
                          Text(
                            _showEnglish ? '收起' : '展开',
                            style: TextStyle(fontSize: 14, color: p.accent),
                          ),
                        ],
                      ),
                    ),
                    if (_showEnglish) ...[
                      const SizedBox(height: 12),
                      Text(
                        entry.definition!,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.6,
                          color: p.subtext,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerButton(
    BuildContext context, {
    required Glyph glyph,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: tooltip,
      child: PressRegion(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(child: GlyphIcon(glyph, size: 24, color: color)),
        ),
      ),
    );
  }

  /// 深灰胶囊（考试标签 / 同义词）。
  Widget _capsule(BuildContext context, String label, {VoidCallback? onTap}) {
    final p = AppPalette.of(context);
    final capsule = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: p.text,
        ),
      ),
    );
    if (onTap == null) return capsule;
    return PressRegion(onTap: onTap, child: capsule);
  }

  Widget _sectionTitle(BuildContext context, String text) {
    final p = AppPalette.of(context);
    return Text(
      text,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: p.subtext,
      ),
    );
  }

  Widget _synonyms(BuildContext context, List<String> synonyms) {
    final dict = ref.watch(dictionaryProvider).value;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final s in synonyms)
          _capsule(
            context,
            s,
            onTap: () {
              final (target, _) = dict?.lookup(s) ?? (null, false);
              if (target != null) openWord(context, ref, target);
            },
          ),
      ],
    );
  }
}
