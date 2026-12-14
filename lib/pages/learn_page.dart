import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../data/pronunciation.dart';
import '../widgets/components.dart';
import '../widgets/glass.dart';

/// 词汇学习：生词本闪卡复习。先看单词回忆释义，点卡片翻面，
/// 上一张/下一张切换，发音与收藏都是真实功能。
class LearnPage extends ConsumerStatefulWidget {
  const LearnPage({super.key});

  @override
  ConsumerState<LearnPage> createState() => _LearnPageState();
}

class _LearnPageState extends ConsumerState<LearnPage> {
  int _index = 0;
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final dict = ref.watch(dictionaryProvider).value;
    final favorites = ref.watch(favoritesProvider).value ?? const <String>[];
    final entries = <WordEntry>[
      if (dict != null)
        for (final w in favorites)
          if (dict.lookup(w).$1 != null) dict.lookup(w).$1!,
    ];
    final index = entries.isEmpty ? 0 : _index.clamp(0, entries.length - 1);
    final entry = entries.isEmpty ? null : entries[index];
    final preferUk = ref.watch(preferUkProvider).value ?? false;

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
                  Text(
                    '词汇学习',
                    style: AppType.pageTitle.copyWith(color: p.textPrimary),
                  ),
                  const Spacer(),
                  if (entry != null)
                    Text(
                      '${index + 1} / ${entries.length}',
                      style: AppType.caption.copyWith(color: p.textTertiary),
                    ),
                ],
              ),
            ),
            Expanded(
              child: entry == null
                  ? const Center(
                      child: EmptyState(
                        icon: Icons.school_outlined,
                        text: '生词本还是空的\n查词时点书签收进来，就能在这里复习',
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(AppSpace.pageMargin),
                      child: Column(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => _revealed = !_revealed),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(AppSpace.xl),
                                decoration: BoxDecoration(
                                  color: p.surface,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      entry.word,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 36,
                                        fontWeight: FontWeight.w600,
                                        height: 1.2,
                                      ).copyWith(color: p.textPrimary),
                                    ),
                                    if (entry.phonetic != null) ...[
                                      const SizedBox(height: AppSpace.sm),
                                      Text(
                                        '/${entry.phonetic}/',
                                        style: AppType.phonetic.copyWith(
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: AppSpace.xl),
                                    if (_revealed)
                                      Text(
                                        entry.briefSense,
                                        textAlign: TextAlign.center,
                                        style: AppType.body.copyWith(
                                          color: p.textPrimary,
                                          height: 1.6,
                                        ),
                                      )
                                    else
                                      Text(
                                        '点卡片看释义',
                                        style: AppType.caption.copyWith(
                                          color: p.textTertiary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpace.lg),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              OpaqueIconButton(
                                icon: Icons.chevron_left,
                                tooltip: '上一张',
                                onPressed: index > 0
                                    ? () => setState(() {
                                        _index = index - 1;
                                        _revealed = false;
                                      })
                                    : null,
                              ),
                              const SizedBox(width: AppSpace.lg),
                              OpaqueIconButton(
                                icon: Icons.volume_up_outlined,
                                tooltip:
                                    humanClipFor(entry.word, uk: preferUk) !=
                                        null
                                    ? (preferUk ? '英音·真人发音' : '美音·真人发音')
                                    : (preferUk ? '英音·TTS 发音' : '美音·TTS 发音'),
                                color: p.brand,
                                onPressed: () => ref
                                    .read(pronouncerProvider)
                                    .pronounce(entry.word, uk: preferUk),
                              ),
                              const SizedBox(width: AppSpace.lg),
                              OpaqueIconButton(
                                icon: Icons.chevron_right,
                                tooltip: '下一张',
                                onPressed: index < entries.length - 1
                                    ? () => setState(() {
                                        _index = index + 1;
                                        _revealed = false;
                                      })
                                    : null,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpace.xl),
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
