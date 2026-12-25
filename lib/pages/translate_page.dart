import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/dictionary.dart';
import '../design_tokens.dart';
import '../providers/providers.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';

/// 翻译：基于离线词库的逐词对照。输入英文单词/短语/句子，
/// 逐词给出词库释义，点任意词进详情。不是机器翻译，不编造整句译文。
///
/// 首页查词与翻译是左右滑动的两个面板（有道式手感），翻译面板
/// 直接嵌在首页 PageView 里滑动切换，不打开新界面；详情页顶部
/// 长句仍可 push 独立翻译页（TranslatePage 带返回头）。
class TranslatePage extends StatelessWidget {
  const TranslatePage({super.key, this.initialText});

  /// 从详情顶部带入的短语/长句。
  final String? initialText;

  @override
  Widget build(BuildContext context) {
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
                  GlassIconButton(
                    icon: Icons.arrow_back,
                    tooltip: '返回',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Text(
                    '翻译',
                    style: AppType.pageTitle.copyWith(color: p.textPrimary),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TranslatePane(initialText: initialText, autofocus: true),
            ),
          ],
        ),
      ),
    );
  }
}

/// 翻译面板本体（首页滑动页 / 独立页共用）。
class TranslatePane extends ConsumerStatefulWidget {
  const TranslatePane({super.key, this.initialText, this.autofocus = false});

  /// 外部带入的短语/长句（首页长句提交时更新）。
  final String? initialText;

  /// 首页 PageView 会预建相邻页，嵌入时绝不能 autofocus，
  /// 否则首页一打开焦点就被翻译框抢走、键盘乱弹。
  final bool autofocus;

  @override
  ConsumerState<TranslatePane> createState() => _TranslatePaneState();
}

class _TranslatePaneState extends ConsumerState<TranslatePane> {
  late final TextEditingController _controller;

  /// 输入框当前文本（未提交不算数）。
  String _input = '';

  /// 已提交文本：翻译框箭头提交后才逐词对照，与查词框的
  /// 放大镜 + 实时候选明确分开。外部带入的长句视为已提交。
  String _submitted = '';

  /// 语言方向：false 英语→简体中文，true 简体中文→英语，可交换。
  bool _zhToEn = false;

  @override
  void initState() {
    super.initState();
    _input = widget.initialText ?? '';
    _submitted = _input;
    _controller = TextEditingController(text: _input);
  }

  @override
  void didUpdateWidget(TranslatePane oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 首页长句提交滑入时带入新文本；用户自己输入不被覆盖
    // （initialText 只在提交动作时变化）。
    if (widget.initialText != oldWidget.initialText &&
        widget.initialText != null) {
      _input = widget.initialText!;
      _submitted = _input;
      _controller.text = _input;
    }
  }

  void _submit() {
    setState(() => _submitted = _input);
    FocusScope.of(context).unfocus();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 短语无词库条目时明确提示逐词对照，不冒充短语释义/整句翻译。
  String _notice(Dictionary? dict) {
    final q = _submitted.trim();
    if (q.isEmpty) return '离线逐词释义，非整句翻译';
    if (!_zhToEn &&
        dict != null &&
        q.contains(' ') &&
        dict.lookupPhrase(q) == null) {
      return '无短语条目，逐词释义，非整句翻译';
    }
    return '离线逐词释义，非整句翻译';
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final dict = ref.watch(dictionaryProvider).value;
    final words = _submitted
        .toLowerCase()
        .split(RegExp(r"[^a-z'-]+"))
        .where((w) => w.isNotEmpty)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.lg,
            AppSpace.pageMargin,
            0,
          ),
          child: Row(
            children: [
              Text(
                _zhToEn ? '简体中文' : '英语',
                style: AppType.body.copyWith(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                key: const ValueKey('translate-swap-direction'),
                icon: const Icon(Icons.swap_horiz, size: 22),
                tooltip: '交换语言方向',
                color: p.brand,
                onPressed: () => setState(() {
                  _zhToEn = !_zhToEn;
                  _submitted = '';
                }),
              ),
              Text(
                _zhToEn ? '英语' : '简体中文',
                style: AppType.body.copyWith(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.md,
            AppSpace.pageMargin,
            0,
          ),
          child: GlassSurface(
            borderRadius: BorderRadius.circular(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const ValueKey('translate-input-field'),
                  controller: _controller,
                  autofocus: widget.autofocus,
                  maxLines: 3,
                  minLines: 2,
                  onChanged: (v) => setState(() => _input = v),
                  style: AppType.body.copyWith(color: p.textPrimary),
                  cursorColor: p.brand,
                  decoration: InputDecoration(
                    hintText: _zhToEn ? '输入中文词语' : '输入英文短语或句子',
                    hintStyle: AppType.body.copyWith(color: p.textTertiary),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.lg,
                      AppSpace.lg,
                      AppSpace.sm,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Row(
                    children: [
                      const Spacer(),
                      if (_input.isNotEmpty)
                        IconButton(
                          key: const ValueKey('translate-clear-button'),
                          icon: const Icon(Icons.close, size: 20),
                          tooltip: '清空输入',
                          color: p.textTertiary,
                          onPressed: () => setState(() {
                            _controller.clear();
                            _input = '';
                            _submitted = '';
                          }),
                        ),
                      // 箭头提交只属于翻译框（查词框是放大镜）。
                      Material(
                        color: _input.trim().isEmpty ? p.surfaceAlt : p.brand,
                        shape: const CircleBorder(),
                        child: InkWell(
                          key: const ValueKey('translate-submit-button'),
                          customBorder: const CircleBorder(),
                          onTap: _input.trim().isEmpty ? null : _submit,
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.arrow_upward,
                              size: 22,
                              color: _input.trim().isEmpty
                                  ? p.textTertiary
                                  : p.onBrand,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_submitted.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.pageMargin,
              AppSpace.lg,
              AppSpace.pageMargin,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '逐词释义',
                  style: AppType.body.copyWith(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _notice(dict),
                  style: AppType.caption.copyWith(color: p.textTertiary),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpace.sm),
        Expanded(
          child: dict == null
              ? const Center(child: CircularProgressIndicator())
              : _submitted.trim().isEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.pageMargin,
                    AppSpace.md,
                    AppSpace.pageMargin,
                    0,
                  ),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Text(
                      '${_notice(dict)} · 点任意单词看词条详情',
                      textAlign: TextAlign.center,
                      style: AppType.caption.copyWith(color: p.textTertiary),
                    ),
                  ),
                )
              : _zhToEn
              ? _zhResults(context, dict)
              : ListView(
                  padding: EdgeInsets.only(
                    top: AppSpace.sm,
                    bottom: AppSpace.xl + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    for (final w in words)
                      if (dict.lookup(w).$1 case final entry?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: WordRow(
                            entry: entry,
                            queryForm: w,
                            showDivider: false,
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.pageMargin,
                            vertical: 10,
                          ),
                          child: Text(
                            '$w · 词库未收录',
                            style: AppType.secondary.copyWith(
                              color: p.textTertiary,
                            ),
                          ),
                        ),
                  ],
                ),
        ),
      ],
    );
  }

  /// 中→英：CC-CEDICT 汉英条目，英文义可点进对应词条（有则跳）。
  Widget _zhResults(BuildContext context, Dictionary dict) {
    final p = Palette.of(context);
    final cedict = ref.watch(cedictProvider).value;
    final q = _submitted.trim();
    if (cedict == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final hits = cedict.search(q, limit: 20);
    if (hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageMargin),
        child: Text(
          '「$q」词库未收录',
          style: AppType.secondary.copyWith(color: p.textTertiary),
        ),
      );
    }
    return ListView(
      padding: EdgeInsets.only(
        top: AppSpace.sm,
        bottom: AppSpace.xl + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        for (final hit in hits)
          InkWell(
            onTap: () {
              final first = hit.senses.split(';').first.trim().toLowerCase();
              final entry = dict.lookup(first).$1;
              if (entry != null) openWord(context, ref, entry);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.pageMargin,
                vertical: 10,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${hit.simplified}  ${hit.pinyinMarks}',
                    style: AppType.wordInline.copyWith(color: p.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hit.senses,
                    style: AppType.secondary.copyWith(color: p.textSecondary),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
