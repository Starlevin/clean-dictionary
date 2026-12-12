import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../providers/providers.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';

/// 翻译：基于离线词库的逐词对照。输入英文单词/短语/句子，
/// 逐词给出词库释义，点任意词进详情。不是机器翻译，不编造整句译文。
class TranslatePage extends ConsumerStatefulWidget {
  const TranslatePage({super.key});

  @override
  ConsumerState<TranslatePage> createState() => _TranslatePageState();
}

class _TranslatePageState extends ConsumerState<TranslatePage> {
  final _controller = TextEditingController();
  String _input = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final dict = ref.watch(dictionaryProvider).value;
    final words = _input
        .toLowerCase()
        .split(RegExp(r"[^a-z'-]+"))
        .where((w) => w.isNotEmpty)
        .toList();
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
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.pageMargin,
                AppSpace.lg,
                AppSpace.pageMargin,
                0,
              ),
              child: GlassSurface(
                borderRadius: BorderRadius.circular(24),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  maxLines: 3,
                  minLines: 2,
                  onChanged: (v) => setState(() => _input = v),
                  style: AppType.body.copyWith(color: p.textPrimary),
                  cursorColor: p.brand,
                  decoration: InputDecoration(
                    hintText: '输入英文短语或句子，逐词对照释义',
                    hintStyle: AppType.body.copyWith(color: p.textTertiary),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.all(AppSpace.lg),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Expanded(
              child: dict == null
                  ? const Center(child: CircularProgressIndicator())
                  : words.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.pageMargin,
                      ),
                      child: Text(
                        '离线词库逐词对照，点任意词条看详情。',
                        style: AppType.caption.copyWith(color: p.textTertiary),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.only(bottom: AppSpace.xl),
                      children: [
                        for (final w in words)
                          if (dict.lookup(w).$1 case final entry?)
                            WordRow(entry: entry)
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
        ),
      ),
    );
  }
}
