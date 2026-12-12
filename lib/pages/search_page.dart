import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_models.dart';
import '../app_name.dart';
import '../data/dictionary.dart';
import '../data/input_router.dart';
import '../data/platform_files.dart';
import '../design_tokens.dart';
import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';
import 'ai_chat_page.dart';
import 'learn_page.dart';
import 'prompt_manager_page.dart';
import 'settings_page.dart';
import 'translate_page.dart';

/// 查词首页（第三阶段）：ChatGPT/Claude 式统一智能输入区 +
/// 专业词典布局。空闲时显示欢迎标题与快捷提示词卡片；
/// 开始输入自动切换为紧凑查词布局（实时联想/汉英结果/路由入口）。
/// 普通查词完全离线，不增加操作步骤。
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
  InputMode _mode = InputMode.auto;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool get _idle => _query.trim().isEmpty;

  /// 提交：按智能路由分发（手动模式优先）。
  void _submit(Dictionary dict, String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    final kind = InputRouter.resolve(q, _mode);
    _focusNode.unfocus();
    switch (kind) {
      case InputKind.word:
        final (entry, _) = dict.lookup(q);
        if (entry != null) {
          openWord(context, ref, entry);
        } else {
          // 查不到留在本页，下方已显示拼写建议。
          _focusNode.requestFocus();
        }
      case InputKind.phrase || InputKind.sentence:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => TranslatePage(initialText: q)),
        );
      case InputKind.chinese:
        // 汉英结果已在下方实时列表展示，无需跳转。
        break;
      case InputKind.question:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AiChatPage(initialPrompt: q),
          ),
        );
      case InputKind.empty:
        break;
    }
  }

  Future<void> _attachFile() async {
    final picked = await PlatformFiles.pickTextFile();
    if (picked == null || !mounted) return;
    final text = picked.content.trim();
    if (text.isEmpty) return;
    // 附件文本填入输入框，由用户确认后按路由处理（不自动发送）。
    final clipped = text.length > 4000 ? text.substring(0, 4000) : text;
    setState(() {
      _controller.text = clipped;
      _query = clipped;
    });
    _focusNode.requestFocus();
  }

  Future<void> _voiceInput() async {
    final text = await PlatformFiles.recognizeSpeech();
    if (text == null || text.trim().isEmpty || !mounted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('语音识别未返回结果（设备可能不支持）')),
        );
      }
      return;
    }
    setState(() {
      _controller.text = text.trim();
      _query = text.trim();
    });
    _focusNode.requestFocus();
  }

  Future<void> _openPrompt(PromptTemplate prompt) async {
    var input = _query.trim();
    if (input.isEmpty && prompt.template.contains('{input}')) {
      final filled = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          final controller = TextEditingController();
          return AlertDialog(
            title: Text(prompt.title),
            content: TextField(
              controller: controller,
              autofocus: true,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: '输入单词、句子或问题',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.of(dialogContext).pop(controller.text.trim()),
                child: const Text('开始'),
              ),
            ],
          );
        },
      );
      if (filled == null || filled.isEmpty || !mounted) return;
      input = filled;
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            AiChatPage(initialPrompt: prompt.render(input), template: prompt),
      ),
    );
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
                    icon: Icons.auto_awesome_outlined,
                    tooltip: 'AI 助手',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AiChatPage()),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.md,
            AppSpace.pageMargin,
            0,
          ),
          child: _smartInput(context, dict),
        ),
        Expanded(
          child: _idle
              ? _idleContent(context, dict)
              : _typingContent(context, dict),
        ),
      ],
    );
  }

  /// 统一智能输入框：多行液态玻璃容器，内含附件/语音/模式/提交。
  Widget _smartInput(BuildContext context, Dictionary dict) {
    final p = Palette.of(context);
    return GlassSurface(
      thick: !_idle,
      borderRadius: BorderRadius.circular(26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            focusNode: _focusNode,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (v) => setState(() => _query = v),
            onSubmitted: (v) => _submit(dict, v),
            style: AppType.body.copyWith(color: p.textPrimary),
            cursorColor: p.brand,
            decoration: InputDecoration(
              hintText: '查单词、短语、句子，或直接提问',
              hintStyle: AppType.body.copyWith(color: p.textTertiary),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                AppIconButton(
                  icon: Icons.attach_file,
                  tooltip: '附件（导入文本文件）',
                  onPressed: _attachFile,
                ),
                AppIconButton(
                  icon: Icons.mic_none_outlined,
                  tooltip: '语音输入',
                  onPressed: _voiceInput,
                ),
                _modeSelector(context),
                const Spacer(),
                if (!_idle)
                  AppIconButton(
                    icon: Icons.close,
                    tooltip: '清空输入',
                    onPressed: () {
                      _controller.clear();
                      setState(() => _query = '');
                      _focusNode.requestFocus();
                    },
                  ),
                GlassIconButton(
                  icon: Icons.arrow_upward,
                  tooltip: '提交',
                  color: _idle ? p.textTertiary : p.brand,
                  size: 40,
                  iconSize: 20,
                  onPressed: _idle ? null : () => _submit(dict, _query),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeSelector(BuildContext context) {
    final p = Palette.of(context);
    return PopupMenuButton<InputMode>(
      tooltip: '输入模式',
      initialValue: _mode,
      onSelected: (mode) => setState(() => _mode = mode),
      itemBuilder: (_) => [
        for (final mode in InputMode.values)
          PopupMenuItem(value: mode, child: Text(mode.label)),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _mode.label,
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
            Icon(Icons.expand_more, size: 16, color: p.textSecondary),
          ],
        ),
      ),
    );
  }

  /// 空闲状态：欢迎标题 + 快捷提示词 + 快捷入口 + 每日一词 + 最近查询。
  Widget _idleContent(BuildContext context, Dictionary dict) {
    final p = Palette.of(context);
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
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.xl,
            AppSpace.pageMargin,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '想查什么？',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  letterSpacing: -0.3,
                ).copyWith(color: p.textPrimary),
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                '离线词库 · ${dict.entries.length} 词，打开即可查词',
                style: AppType.caption.copyWith(color: p.textTertiary),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        _promptCards(context),
        const SizedBox(height: AppSpace.sectionGap),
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

  /// 快捷提示词卡片：默认 4 个（收藏优先），其余经「更多」进入。
  Widget _promptCards(BuildContext context) {
    final p = Palette.of(context);
    final prompts = ref.watch(promptsProvider).value ?? const [];
    if (prompts.isEmpty) return const SizedBox.shrink();
    final sorted = [...prompts]
      ..sort((a, b) {
        if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
        return a.sortOrder.compareTo(b.sortOrder);
      });
    final visible = sorted.take(4).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'AI 快捷提示词',
                  style: AppType.caption.copyWith(
                    color: p.textTertiary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => _showAllPrompts(context, sorted),
                style: TextButton.styleFrom(
                  foregroundColor: p.brand,
                  minimumSize: const Size(44, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('更多'),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: AppSpace.sm,
              crossAxisSpacing: AppSpace.sm,
              mainAxisExtent: 64,
            ),
            itemCount: visible.length,
            itemBuilder: (context, i) {
              final prompt = visible[i];
              return InkWell(
                onTap: () => _openPrompt(prompt),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.lg,
                    vertical: AppSpace.md,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.divider),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.bolt_outlined,
                        size: 20,
                        color: p.brand,
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Text(
                          prompt.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.bodySmall.copyWith(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (prompt.favorite)
                        Icon(Icons.star, size: 16, color: p.brand),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showAllPrompts(BuildContext context, List<PromptTemplate> prompts) {
    final p = Palette.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg,
                  AppSpace.lg,
                  AppSpace.lg,
                  AppSpace.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '全部快捷提示词',
                        style: AppType.sectionTitle.copyWith(
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PromptManagerPage(),
                          ),
                        );
                      },
                      child: const Text('管理'),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: prompts.length,
                  itemBuilder: (context, i) {
                    final prompt = prompts[i];
                    return ListTile(
                      leading: Icon(
                        prompt.favorite ? Icons.star : Icons.bolt_outlined,
                        color: p.brand,
                        size: 20,
                      ),
                      title: Text(
                        prompt.title,
                        style: AppType.body.copyWith(color: p.textPrimary),
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _openPrompt(prompt);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 输入状态：紧凑专业查词布局，按路由类型展示实时结果。
  Widget _typingContent(BuildContext context, Dictionary dict) {
    final kind = InputRouter.resolve(_query, _mode);
    return switch (kind) {
      InputKind.chinese => _chineseResults(context, dict),
      InputKind.sentence => _routeCard(
        context,
        icon: Icons.translate_outlined,
        title: '英文长句',
        subtitle: '离线逐词对照，或用 AI 翻译与语法解析',
        actionLabel: '打开翻译',
        onAction: () => _submit(dict, _query),
      ),
      InputKind.question => _routeCard(
        context,
        icon: Icons.auto_awesome_outlined,
        title: 'AI 助手',
        subtitle: '这看起来是一个问题，交给 AI 回答（需已配置 AI 服务）',
        actionLabel: '提问',
        onAction: () => _submit(dict, _query),
      ),
      _ => _suggestions(context, dict, showPhraseEntry: kind == InputKind.phrase),
    };
  }

  Widget _routeCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    final p = Palette.of(context);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.lg,
        AppSpace.pageMargin,
        120,
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpace.lg),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.divider),
          ),
          child: Row(
            children: [
              Icon(icon, size: 24, color: p.brand),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppType.body.copyWith(
                        color: p.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppType.caption.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              FilledButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ),
        ),
      ],
    );
  }

  /// 汉英结果：中文义项反向索引实时检索。
  Widget _chineseResults(BuildContext context, Dictionary dict) {
    final p = Palette.of(context);
    final hits = dict.searchChinese(_query);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(top: AppSpace.sm, bottom: 120),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.sm,
            AppSpace.pageMargin,
            AppSpace.sm,
          ),
          child: Text(
            '汉英 · 「${_query.trim()}」',
            style: AppType.caption.copyWith(
              color: p.textTertiary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (hits.isEmpty)
          EmptyState(
            icon: Icons.search_off_outlined,
            text: '词库中没有「${_query.trim()}」对应的英文词\n可切换 AI 助手模式提问',
          )
        else
          for (final e in hits) WordRow(entry: e),
      ],
    );
  }

  /// 实时联想；无前缀命中时给拼写相近建议。
  Widget _suggestions(
    BuildContext context,
    Dictionary dict, {
    bool showPhraseEntry = false,
  }) {
    final firstWord = _query.trim().split(RegExp(r'\s+')).first;
    final hits = dict.suggest(firstWord);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(top: AppSpace.sm, bottom: 120),
      children: [
        if (showPhraseEntry)
          ListTile(
            leading: const Icon(Icons.translate_outlined),
            title: Text('逐词对照翻译「${_query.trim()}」'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _submit(dict, _query),
          ),
        if (hits.isNotEmpty)
          for (final e in hits) WordRow(entry: e)
        else ...[
          EmptyState(
            icon: Icons.search_off_outlined,
            text: dict.similar(firstWord).isEmpty
                ? '没有找到「$firstWord」'
                : '没有找到「$firstWord」，你是不是想查：',
          ),
          for (final e in dict.similar(firstWord)) WordRow(entry: e),
        ],
      ],
    );
  }

  void _openRandom(Dictionary dict) {
    final pool = dict.entries.where((e) => e.phonetic != null).toList();
    final entry = pool[Random().nextInt(pool.length)];
    openWord(context, ref, entry);
  }

  /// 四个快捷入口：圆形液态玻璃图标容器，均为真实功能。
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
