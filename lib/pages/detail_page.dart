import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../appearance/appearance_scope.dart';
import '../design_tokens.dart';
import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';

/// 单词详情：核心释义首屏，例句/同反义词/词形/英英分区渐进展示。
/// 顶部紧凑搜索栏可直接再查（替换当前页）。
class DetailPage extends ConsumerStatefulWidget {
  const DetailPage({super.key, required this.entry});

  final WordEntry entry;

  @override
  ConsumerState<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends ConsumerState<DetailPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _showEnglish = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _searchAgain(String raw) {
    final dict = ref.read(dictionaryProvider).value;
    if (dict == null) return;
    final (entry, _) = dict.lookup(raw);
    if (entry == null || entry.word == widget.entry.word) return;
    ref.read(historyProvider.notifier).record(entry.word);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => DetailPage(entry: entry)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final p = Palette.of(context);
    final favorites = ref.watch(favoritesProvider).value ?? const [];
    final isFavorite = favorites.contains(entry.word);
    final online = ref.watch(onlineEntryProvider(entry.word)).value;

    final scope = AppearanceScope.maybeOf(context);
    // 详情背景：solid 用独立纯色；wallpaper 透明透出壁纸层；
    // follow 用主题脚手架背景（null）。
    final detailBg = switch (scope?.config.detailBackground) {
      DetailBackground.solid => scope!.detailBackgroundColor,
      DetailBackground.wallpaper => Colors.transparent,
      _ => null,
    };
    return Scaffold(
      backgroundColor: detailBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.paddingOf(context).top + 64,
              ),
              child: _content(context, entry, online),
            ),
          ),
          // 顶部浮动玻璃工具栏：返回 / 再查搜索 / 收藏 / 分享。
          Positioned(
            top: MediaQuery.paddingOf(context).top + AppSpace.sm,
            left: AppSpace.pageMargin,
            right: AppSpace.pageMargin,
            child: Row(
              children: [
                GlassIconButton(
                  icon: Icons.arrow_back,
                  tooltip: '返回',
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: WordSearchField(
                    controller: _controller,
                    focusNode: _focusNode,
                    height: 44,
                    onChanged: (_) {},
                    onSubmitted: _searchAgain,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                GlassIconButton(
                  icon: isFavorite ? Icons.bookmark : Icons.bookmark_border,
                  tooltip: isFavorite ? '移出生词本' : '加入生词本',
                  color: isFavorite ? p.brand : p.textSecondary,
                  onPressed: () =>
                      ref.read(favoritesProvider.notifier).toggle(entry.word),
                ),
                const SizedBox(width: AppSpace.sm),
                GlassIconButton(
                  icon: Icons.share_outlined,
                  tooltip: '分享',
                  onPressed: () => _share(entry),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _share(WordEntry entry) async {
    final text =
        '${entry.word}'
        '${entry.phonetic != null ? ' /${entry.phonetic}/' : ''}\n'
        '${entry.briefSense}\n— Lexisle';
    try {
      await const MethodChannel(
        'lexisle/platform',
      ).invokeMethod<void>('shareText', {'text': text});
    } on MissingPluginException {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已复制到剪贴板')));
      }
    }
  }

  Widget _content(BuildContext context, WordEntry entry, OnlineEntry? online) {
    final p = Palette.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.lg,
        AppSpace.pageMargin,
        AppSpace.xl,
      ),
      children: [
        Text(
          entry.word,
          style:
              AppearanceScope.maybeOf(
                context,
              )?.wordStyle(AppType.wordTitle.copyWith(color: p.textPrimary)) ??
              AppType.wordTitle.copyWith(color: p.textPrimary),
        ),
        const SizedBox(height: AppSpace.md),
        _phonetics(context, entry, online),
        if (entry.tagLabels.isNotEmpty || entry.frq != null) ...[
          const SizedBox(height: AppSpace.lg),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              for (final label in entry.tagLabels) InfoTag(label: label),
              if (entry.frq != null) InfoTag(label: '词频 ${entry.frq}'),
            ],
          ),
        ],
        const SizedBox(height: AppSpace.sectionGap),
        // 核心释义，按词性分组。
        for (final (pos, senses) in entry.senseGroups) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 48,
                child: Text(
                  pos.isEmpty ? '' : '$pos.',
                  style: AppType.pos.copyWith(color: p.brand),
                ),
              ),
              Expanded(
                child: Text(
                  senses.join('；'),
                  style: AppType.body.copyWith(
                    color: p.textPrimary,
                    height:
                        AppearanceScope.maybeOf(context)?.config.lineHeight ??
                        1.5,
                  ),
                ),
              ),
            ],
          ),
          // 释义条目间距由外观配置 definitionSpacing 决定。
          SizedBox(
            height:
                AppearanceScope.maybeOf(context)?.config.definitionSpacing ??
                AppSpace.md,
          ),
        ],
        if (online != null && online.examples.isNotEmpty) ...[
          _section(context, '例句'),
          for (final example in online.examples) ...[
            Text(
              example,
              style:
                  AppearanceScope.maybeOf(context)?.enStyle(
                    AppType.body.copyWith(color: p.textPrimary, height: 1.55),
                  ) ??
                  AppType.body.copyWith(color: p.textPrimary, height: 1.55),
            ),
            const SizedBox(height: AppSpace.md),
          ],
        ],
        if (online != null && online.synonyms.isNotEmpty) ...[
          _section(context, '同义词'),
          _wordTags(context, online.synonyms),
        ],
        if (online != null && online.antonyms.isNotEmpty) ...[
          _section(context, '反义词'),
          _wordTags(context, online.antonyms),
        ],
        if (entry.exchangeForms.isNotEmpty) ...[
          _section(context, '词形变化'),
          Wrap(
            spacing: AppSpace.lg,
            runSpacing: AppSpace.sm,
            children: [
              for (final (name, form) in entry.exchangeForms)
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$name ',
                        style: AppType.caption.copyWith(color: p.textSecondary),
                      ),
                      TextSpan(
                        text: form,
                        style: AppType.bodySmall.copyWith(color: p.textPrimary),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        if (entry.definition != null) ...[
          const SizedBox(height: AppSpace.sectionGap),
          Divider(height: 1, color: p.divider),
          InkWell(
            onTap: () => setState(() => _showEnglish = !_showEnglish),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '英英释义',
                      style: AppType.sectionTitle.copyWith(
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  Icon(
                    _showEnglish ? Icons.expand_less : Icons.expand_more,
                    size: 22,
                    color: p.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_showEnglish)
            Text(
              entry.definition!,
              style:
                  AppearanceScope.maybeOf(context)?.enStyle(
                    AppType.bodySmall.copyWith(
                      color: p.textSecondary,
                      height: 1.6,
                    ),
                  ) ??
                  AppType.bodySmall.copyWith(
                    color: p.textSecondary,
                    height: 1.6,
                  ),
            ),
        ],
      ],
    );
  }

  /// 英/美音标各一行、独立发音按钮；在线音标缺失时用离线音标兜底一行。
  Widget _phonetics(
    BuildContext context,
    WordEntry entry,
    OnlineEntry? online,
  ) {
    final p = Palette.of(context);
    final uk = online?.phoneticUk;
    final us = online?.phoneticUs;
    Widget row(String label, String text, bool preferUk) {
      return Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              label,
              style: AppType.caption.copyWith(color: p.textTertiary),
            ),
          ),
          Text(text, style: AppType.phonetic.copyWith(color: p.textSecondary)),
          const SizedBox(width: AppSpace.xs),
          AppIconButton(
            icon: Icons.volume_up_outlined,
            tooltip: '$label发音',
            color: p.brand,
            onPressed: () => ref
                .read(pronouncerProvider)
                .speak(entry.word, preferUk: preferUk, online: online),
          ),
        ],
      );
    }

    if (uk == null && us == null) {
      if (entry.phonetic == null) return const SizedBox.shrink();
      final preferUk = ref.watch(preferUkProvider).value ?? false;
      return row(preferUk ? '英' : '美', '/${entry.phonetic}/', preferUk);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (uk != null) row('英', uk, true),
        if (us != null) row('美', us, false),
      ],
    );
  }

  Widget _section(BuildContext context, String title) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpace.sectionGap,
        bottom: AppSpace.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 1, color: p.divider),
          const SizedBox(height: AppSpace.lg),
          Text(
            title,
            style: AppType.sectionTitle.copyWith(color: p.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _wordTags(BuildContext context, List<String> words) {
    final dict = ref.watch(dictionaryProvider).value;
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.sm,
      children: [
        for (final w in words)
          InfoTag(
            label: w,
            onTap: () {
              final (target, _) = dict?.lookup(w) ?? (null, false);
              if (target != null) openWord(context, ref, target);
            },
          ),
      ],
    );
  }
}
