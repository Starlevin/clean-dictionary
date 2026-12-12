import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_name.dart';
import '../data/dictionary.dart';
import '../design_tokens.dart';
import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';
import 'learn_page.dart';
import 'translate_page.dart';
import 'settings_page.dart';

/// 查词首页：应用栏 + 搜索 + 快捷入口 + 每日一词 + 最近查询。
/// 输入时切换为实时联想 / 拼写建议列表。
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, required this.onOpenTab});

  /// 切换底部 tab（0 查词 / 1 生词本 / 2 历史）。
  final ValueChanged<int> onOpenTab;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit(Dictionary dict, String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    final (entry, _) = dict.lookup(q);
    if (entry != null) {
      _focusNode.unfocus();
      openWord(context, ref, entry);
    }
    // 查不到时留在本页，下方已显示拼写建议。
  }

  @override
  Widget build(BuildContext context) {
    final dictAsync = ref.watch(dictionaryProvider);
    final p = Palette.of(context);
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
                  Text(
                    kAppName,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      letterSpacing: -0.3,
                    ).copyWith(color: p.textPrimary),
                  ),
                  const Spacer(),
                  GlassIconButton(
                    icon: Icons.settings_outlined,
                    tooltip: '设置',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SettingsPage()),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: dictAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => const Center(
                  child: EmptyState(
                    icon: Icons.error_outline,
                    text: '词库加载失败，请重新打开应用',
                  ),
                ),
                data: (dict) => _body(context, dict),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, Dictionary dict) {
    final p = Palette.of(context);
    final searching = _query.trim().isNotEmpty;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.sm,
            AppSpace.pageMargin,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WordSearchField(
                controller: _controller,
                focusNode: _focusNode,
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (v) => _submit(dict, v),
              ),
              const SizedBox(height: AppSpace.sm),
              Row(
                children: [
                  // 紧凑语言方向控件（当前仅英汉，方向固定展示）。
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
                    ),
                    child: Text(
                      '英 → 中',
                      style: AppType.caption.copyWith(color: p.textSecondary),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '离线词库 · ${dict.entries.length} 词',
                    style: AppType.caption.copyWith(color: p.textTertiary),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: searching
              ? _suggestions(context, dict)
              : _homeContent(context, dict),
        ),
      ],
    );
  }

  /// 实时联想；无前缀命中时给拼写相近建议。
  Widget _suggestions(BuildContext context, Dictionary dict) {
    final hits = dict.suggest(_query);
    if (hits.isNotEmpty) {
      return ListView.builder(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(top: AppSpace.sm, bottom: 120),
        itemCount: hits.length,
        itemBuilder: (context, i) => WordRow(entry: hits[i]),
      );
    }
    final similar = dict.similar(_query);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(top: AppSpace.sm, bottom: 120),
      children: [
        EmptyState(
          icon: Icons.search_off_outlined,
          text: similar.isEmpty
              ? '没有找到「${_query.trim()}」'
              : '没有找到「${_query.trim()}」，你是不是想查：',
        ),
        for (final e in similar) WordRow(entry: e),
      ],
    );
  }

  Widget _homeContent(BuildContext context, Dictionary dict) {
    final daily = dict.dailyWord(DateTime.now());
    final history = ref.watch(historyProvider).value ?? const <String>[];
    final recent = <WordEntry>[
      for (final w in history.take(8))
        if (dict.lookup(w).$1 != null) dict.lookup(w).$1!,
    ];
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 120),
      children: [
        const SizedBox(height: AppSpace.lg),
        _quickActions(context, dict, daily),
        const SizedBox(height: AppSpace.sectionGap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageMargin),
          child: SectionHeader(
            title: '每日一词',
            actionLabel: '随机一词',
            onAction: () => _openRandom(dict),
          ),
        ),
        _dailyWord(context, daily),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sectionGap),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.pageMargin,
            ),
            child: SectionHeader(
              title: '最近查询',
              actionLabel: '全部历史',
              onAction: () => widget.onOpenTab(2),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          for (final e in recent)
            Dismissible(
              key: ValueKey('recent-${e.word}'),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: AppSpace.pageMargin),
                color: AppColors.danger.withValues(alpha: 0.12),
                child: const Icon(
                  Icons.delete_outline,
                  size: 22,
                  color: AppColors.danger,
                ),
              ),
              onDismissed: (_) =>
                  ref.read(historyProvider.notifier).remove(e.word),
              child: GestureDetector(
                onLongPress: () => _confirmRemoveRecent(e),
                child: WordRow(entry: e),
              ),
            ),
        ],
      ],
    );
  }

  void _openRandom(Dictionary dict) {
    final pool = dict.entries.where((e) => e.phonetic != null).toList();
    final entry = pool[Random().nextInt(pool.length)];
    openWord(context, ref, entry);
  }

  /// 四个快捷入口：圆形液态玻璃图标容器。
  /// 翻译=离线逐词对照，词汇学习=生词本闪卡复习，均为真实功能；
  /// 生词本/历史已有底导航，不重复占位。
  Widget _quickActions(BuildContext context, Dictionary dict, WordEntry daily) {
    final p = Palette.of(context);
    final items = <(IconData, String, VoidCallback)>[
      (
        Icons.translate_outlined,
        '翻译',
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const TranslatePage())),
      ),
      (
        Icons.calendar_today_outlined,
        '每日一词',
        () => openWord(context, ref, daily),
      ),
      (Icons.shuffle, '随机一词', () => _openRandom(dict)),
      (
        Icons.school_outlined,
        '词汇学习',
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const LearnPage())),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageMargin),
      child: Row(
        children: [
          for (final (icon, label, onTap) in items)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: Column(
                  children: [
                    GlassSurface(
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(icon, size: 23, color: p.brand),
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      label,
                      style: AppType.caption.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _confirmRemoveRecent(WordEntry entry) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.delete_outline, color: AppColors.danger),
          title: Text('删除「${entry.word}」这条历史'),
          onTap: () {
            ref.read(historyProvider.notifier).remove(entry.word);
            Navigator.of(sheetContext).pop();
          },
        ),
      ),
    );
  }

  /// 每日一词：首页标志性区域，编辑式排版 + 小型玻璃控件。
  Widget _dailyWord(BuildContext context, WordEntry entry) {
    final p = Palette.of(context);
    final favorites = ref.watch(favoritesProvider).value ?? const [];
    final isFavorite = favorites.contains(entry.word);
    final preferUk = ref.watch(preferUkProvider).value ?? false;
    final online = ref.watch(onlineEntryProvider(entry.word)).value;
    final (pos, senses) = entry.senseGroups.isEmpty
        ? ('', const <String>[])
        : entry.senseGroups.first;
    final now = DateTime.now();
    final dateLabel = '${now.month}月${now.day}日 · DAILY WORD';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.md,
        AppSpace.pageMargin,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.lg),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dateLabel,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ).copyWith(color: p.textTertiary),
            ),
            const SizedBox(height: AppSpace.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => openWord(context, ref, entry),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.word,
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w600,
                            height: 1.15,
                            letterSpacing: -0.4,
                          ).copyWith(color: p.textPrimary),
                        ),
                        if (entry.phonetic != null) ...[
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            '/${entry.phonetic}/',
                            style: AppType.phonetic.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                GlassIconButton(
                  icon: Icons.volume_up_outlined,
                  tooltip: preferUk ? '英音发音' : '美音发音',
                  color: p.brand,
                  size: 40,
                  iconSize: 20,
                  onPressed: () => ref
                      .read(pronouncerProvider)
                      .speak(entry.word, preferUk: preferUk, online: online),
                ),
                const SizedBox(width: AppSpace.sm),
                GlassIconButton(
                  icon: isFavorite ? Icons.bookmark : Icons.bookmark_border,
                  tooltip: isFavorite ? '移出生词本' : '加入生词本',
                  color: isFavorite ? p.brand : p.textSecondary,
                  size: 40,
                  iconSize: 20,
                  onPressed: () =>
                      ref.read(favoritesProvider.notifier).toggle(entry.word),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            Text.rich(
              TextSpan(
                children: [
                  if (pos.isNotEmpty)
                    TextSpan(
                      text: '$pos.  ',
                      style: AppType.pos.copyWith(color: p.brand),
                    ),
                  TextSpan(
                    text: senses.take(4).join('；'),
                    style: AppType.body.copyWith(color: p.textPrimary),
                  ),
                ],
              ),
            ),
            if (online != null && online.examples.isNotEmpty) ...[
              const SizedBox(height: AppSpace.md),
              Text(
                online.examples.first,
                style: AppType.secondary.copyWith(
                  color: p.textSecondary,
                  height: 1.55,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
