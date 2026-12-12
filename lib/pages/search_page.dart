import 'dart:math';

import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../app_name.dart';
import '../data/dictionary.dart';
import '../data/quotes.dart';
import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';

enum _Mode { classic, daily }

/// 查词首页：有道式面板骨架——
/// 顶部菜单圆钮 + 居中胶囊分段（经典 | 每日）、中央大字标识、
/// 大圆角输入卡、彩色功能格子。开始输入后大字与格子让位给联想列表。
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, required this.onOpenTab});

  /// 跳到外壳的某个 tab（1=生词本，2=历史/设置）。
  final ValueChanged<int> onOpenTab;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String _query = '';
  int _quoteOffset = 0;
  _Mode _mode = _Mode.classic;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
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
    if (entry != null) openWord(context, ref, entry);
    // 查不到时下方已展示相近建议，不弹窗。
  }

  void _randomWord(Dictionary dict) {
    final pool = dict.entries
        .where((e) => e.tag != null && e.phonetic != null)
        .toList();
    if (pool.isEmpty) return;
    openWord(context, ref, pool[Random().nextInt(pool.length)]);
  }

  void _speakCurrent(Dictionary dict) {
    final preferUk = ref.read(preferUkProvider).value ?? false;
    final (entry, _) = dict.lookup(_query);
    final word = entry?.word ?? _query.trim();
    if (word.isEmpty) return;
    ref.read(pronouncerProvider).speak(word, preferUk: preferUk);
  }

  @override
  Widget build(BuildContext context) {
    final dictAsync = ref.watch(dictionaryProvider);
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
              _topBar(context),
              if (searching) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: _inputCard(context, dict, compact: true),
                ),
                Expanded(
                  child: _results(
                    context,
                    suggestions: suggestions,
                    similar: similar,
                    viaLemma: viaLemma ? exact : null,
                  ),
                ),
              ] else
                Expanded(child: _home(context, dict)),
            ],
          ),
        );
      },
    );
  }

  /// 顶部：左上圆形菜单钮（去历史/设置页）+ 居中胶囊分段。
  Widget _topBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Row(
        children: [
          _circleButton(
            context,
            glyph: AppGlyphs.menu,
            tooltip: '历史与设置',
            onTap: () => widget.onOpenTab(2),
          ),
          const Spacer(),
          LiquidGlass(
            style: LiquidGlassStyle.pill(context.colorScheme),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.all(4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _segment(context, '经典', _Mode.classic),
                  _segment(context, '每日', _Mode.daily),
                ],
              ),
            ),
          ),
          const Spacer(),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _segment(BuildContext context, String label, _Mode mode) {
    final p = AppPalette.of(context);
    final selected = _mode == mode;
    return PressRegion(
      onTap: () => setState(() => _mode = mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? p.cardAlt : const Color(0x00000000),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 16,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? p.text : p.subtext,
          ),
        ),
      ),
    );
  }

  Widget _home(BuildContext context, Dictionary dict) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        const SizedBox(height: 64),
        _quoteBubble(context),
        const SizedBox(height: 26),
        _wordmark(context),
        const SizedBox(height: 72),
        _inputCard(context, dict, compact: false),
        const SizedBox(height: 30),
        if (_mode == _Mode.classic)
          _featureGrid(context, dict)
        else
          _dailyPanel(context, dict),
      ],
    );
  }

  /// logo 上方的小气泡（截图里广告气泡的位置）：问候 + 语录译文，点一下换一条。
  Widget _quoteBubble(BuildContext context) {
    final p = AppPalette.of(context);
    final quote = _quote;
    return Center(
      child: PressRegion(
        onTap: () => setState(() => _quoteOffset++),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 320),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: p.isDark ? const Color(0xFFFFFFFF) : p.card,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$_greeting · ${quote.translation}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: p.isDark ? const Color(0xFF000000) : p.text,
            ),
          ),
        ),
      ),
    );
  }

  /// 中央大字标识：应用名逐字排开，中间嵌一个蓝色小菱形。
  Widget _wordmark(BuildContext context) {
    final p = AppPalette.of(context);
    final chars = kAppName.characters.toList();
    final mid = chars.length ~/ 2;
    final style = TextStyle(
      fontSize: 56,
      fontWeight: FontWeight.w800,
      height: 1.1,
      color: p.text,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < chars.length; i++) ...[
          if (i == mid && chars.length > 1) ...[
            const SizedBox(width: 18),
            Transform.rotate(
              angle: 0.7853981633974483,
              child: Container(
                width: 15,
                height: 15,
                decoration: BoxDecoration(
                  border: Border.all(color: p.accent, width: 2),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(width: 18),
          ] else if (i > 0)
            const SizedBox(width: 14),
          Text(chars[i], style: style),
        ],
      ],
    );
  }

  /// 大圆角输入卡：英 → 中、大字号输入、底部圆形按钮排。
  Widget _inputCard(
    BuildContext context,
    Dictionary dict, {
    required bool compact,
  }) {
    final p = AppPalette.of(context);
    final searching = _query.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 14),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: p.border, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '英 → 中',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
              const Spacer(),
              Text(
                '离线词库 · ${dict.entries.length} 词',
                style: TextStyle(fontSize: 12, color: p.subtext),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _controller,
            focusNode: _focusNode,
            decoration: InputDecoration.collapsed(
              hintText: '输入要翻译的单词或句子',
              hintStyle: TextStyle(fontSize: 21, color: p.subtext),
            ),
            style: TextStyle(fontSize: 21, color: p.text, height: 1.35),
            maxLines: compact ? 1 : 2,
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _query = v),
            onSubmitted: (_) => _submit(dict),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _circleButton(
                context,
                glyph: AppGlyphs.plus,
                tooltip: '随机一词',
                onTap: () => _randomWord(dict),
              ),
              const Spacer(),
              if (searching) ...[
                _circleButton(
                  context,
                  glyph: AppGlyphs.close,
                  tooltip: '清空',
                  onTap: () {
                    _controller.clear();
                    setState(() => _query = '');
                    _focusNode.requestFocus();
                  },
                ),
                const SizedBox(width: 12),
                _circleButton(
                  context,
                  glyph: AppGlyphs.speaker,
                  tooltip: '发音',
                  onTap: () => _speakCurrent(dict),
                ),
                const SizedBox(width: 12),
              ],
              // 蓝色主按钮：查词。
              PressRegion(
                onTap: () => _submit(dict),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: p.accent,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: GlyphIcon(
                      AppGlyphs.search,
                      size: 24,
                      color: p.onAccent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _circleButton(
    BuildContext context, {
    required Glyph glyph,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      label: tooltip,
      child: PressRegion(
        onTap: onTap,
        child: LiquidGlass(
          style: LiquidGlassStyle.regular(context.colorScheme),
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(child: GlyphIcon(glyph, size: 22, color: p.text)),
          ),
        ),
      ),
    );
  }

  /// 功能格子：只放真实功能，彩色圆角图标 + 文字，4 列两排。
  Widget _featureGrid(BuildContext context, Dictionary dict) {
    final preferUk = ref.watch(preferUkProvider).value ?? false;
    final items = <(Glyph, String, Color, VoidCallback)>[
      (
        AppGlyphs.book,
        '单词本',
        const Color(0xFF4D8DFF),
        () => widget.onOpenTab(1),
      ),
      (
        AppGlyphs.clock,
        '查词历史',
        const Color(0xFFFF9F43),
        () => widget.onOpenTab(2),
      ),
      (
        AppGlyphs.calendar,
        '每日一词',
        const Color(0xFF2ED573),
        () => setState(() => _mode = _Mode.daily),
      ),
      (
        AppGlyphs.dice,
        '随机一词',
        const Color(0xFFFF6B81),
        () => _randomWord(dict),
      ),
      (
        AppGlyphs.quote,
        '每日语录',
        const Color(0xFFA55EEA),
        () => setState(() {
          _mode = _Mode.daily;
          _quoteOffset++;
        }),
      ),
      (
        AppGlyphs.speaker,
        preferUk ? '发音·英音' : '发音·美音',
        const Color(0xFF1ABC9C),
        () => ref.read(preferUkProvider.notifier).set(!preferUk),
      ),
      (
        AppGlyphs.gear,
        '设置',
        const Color(0xFF7F8FA6),
        () => widget.onOpenTab(2),
      ),
      (
        AppGlyphs.trash,
        '清除历史',
        const Color(0xFFEE5253),
        () => ref.read(historyProvider.notifier).clear(),
      ),
    ];
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 22,
      crossAxisSpacing: 8,
      childAspectRatio: 0.82,
      children: [
        for (final (glyph, label, color, onTap) in items)
          _featureItem(context, glyph, label, color, onTap),
      ],
    );
  }

  Widget _featureItem(
    BuildContext context,
    Glyph glyph,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    final p = AppPalette.of(context);
    return PressRegion(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Center(
              child: GlyphIcon(glyph, size: 27, color: const Color(0xFFFFFFFF)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13.5, color: p.text),
          ),
        ],
      ),
    );
  }

  /// 每日模式：语录全文 + 每日一词一行，不堆卡片。
  Widget _dailyPanel(BuildContext context, Dictionary dict) {
    final p = AppPalette.of(context);
    final quote = _quote;
    final daily = dict.dailyWord(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PressRegion(
          onTap: () => setState(() => _quoteOffset++),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                quote.text,
                style: TextStyle(fontSize: 20, height: 1.45, color: p.text),
              ),
              const SizedBox(height: 10),
              Text(
                quote.translation,
                style: TextStyle(fontSize: 15, height: 1.5, color: p.subtext),
              ),
              const SizedBox(height: 8),
              Text(
                '—— ${quote.author}',
                style: TextStyle(fontSize: 13, color: p.subtext),
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),
        Text(
          '每日一词',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.subtext,
          ),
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
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: p.text,
                    ),
                  ),
                  if (daily.phonetic != null) ...[
                    const SizedBox(width: 10),
                    Text(
                      '/${daily.phonetic}/',
                      style: TextStyle(fontSize: 15, color: p.subtext),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                daily.briefSense,
                style: TextStyle(fontSize: 15, color: p.subtext),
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
    final p = AppPalette.of(context);
    if (suggestions.isEmpty && similar.isEmpty) {
      return const EmptyHint('没有找到这个词，换个拼写试试');
    }
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 32),
      children: [
        if (viaLemma != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
            child: Text(
              '“$_query” 是 ${viaLemma.word} 的变形',
              style: TextStyle(fontSize: 13, color: p.subtext),
            ),
          ),
        for (final e in suggestions) WordRow(entry: e),
        if (similar.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
            child: Text(
              '你是不是想查',
              style: TextStyle(fontSize: 13, color: p.subtext),
            ),
          ),
          for (final e in similar) WordRow(entry: e),
        ],
      ],
    );
  }
}
