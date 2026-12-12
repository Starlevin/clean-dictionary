import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_models.dart';
import '../ai/prompt_io.dart';
import '../data/platform_files.dart';
import '../design_tokens.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';

/// 快捷提示词管理：新增 / 编辑 / 收藏 / 排序 / 选择默认模型。
/// 内置提示词可收藏、排序、改默认模型，内容编辑会另存为自定义副本。
class PromptManagerPage extends ConsumerWidget {
  const PromptManagerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final prompts = ref.watch(promptsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: const Text('快捷提示词'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_open_outlined),
            tooltip: '导入提示词（JSON）',
            onPressed: () => _import(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.ios_share_outlined),
            tooltip: '导出提示词（JSON）',
            onPressed: () => _export(context, ref, prompts),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref, null),
        icon: const Icon(Icons.add),
        label: const Text('自定义提示词'),
      ),
      body: prompts.isEmpty
          ? const Center(
              child: EmptyState(icon: Icons.bolt_outlined, text: '还没有提示词'),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.pageMargin,
                    AppSpace.sm,
                    AppSpace.pageMargin,
                    AppSpace.sm,
                  ),
                  child: Text(
                    '首页只显示选定的 4 个（收藏优先）。模板变量：'
                    '{input} 输入原文、{word} 单词、{sentence} 整句、'
                    '{language} 回答语言（默认中文）、{level} 难度（默认通用），'
                    '使用时自动替换。',
                    style: AppType.caption.copyWith(color: p.textSecondary),
                  ),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: prompts.length,
                    onReorder: (oldIndex, newIndex) {
                      final list = [...prompts];
                      if (newIndex > oldIndex) newIndex--;
                      list.insert(newIndex, list.removeAt(oldIndex));
                      ref.read(promptsProvider.notifier).save(list);
                    },
                    itemBuilder: (context, i) {
                      final prompt = prompts[i];
                      return ListTile(
                        key: ValueKey(prompt.id),
                        leading: AppIconButton(
                          icon: prompt.favorite
                              ? Icons.star
                              : Icons.star_border,
                          tooltip: prompt.favorite ? '取消收藏' : '收藏',
                          color: prompt.favorite ? p.brand : p.textTertiary,
                          onPressed: () {
                            final list = [...prompts];
                            list[i] = prompt.copyWith(
                              favorite: !prompt.favorite,
                            );
                            ref.read(promptsProvider.notifier).save(list);
                          },
                        ),
                        title: Text(
                          prompt.title,
                          style: AppType.body.copyWith(color: p.textPrimary),
                        ),
                        subtitle: Text(
                          prompt.template,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.caption.copyWith(
                            color: p.textSecondary,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIconButton(
                              icon: Icons.edit_outlined,
                              tooltip: '编辑',
                              onPressed: () => _edit(context, ref, prompt),
                            ),
                            const Icon(Icons.drag_handle, size: 20),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    List<PromptTemplate> prompts,
  ) async {
    if (prompts.isEmpty) return;
    final json = PromptIo.encode(prompts);
    final ok = await PlatformFiles.saveTextFile('lexisle-prompts.json', json);
    if (!ok) {
      final shared = await PlatformFiles.shareText(json);
      if (!shared && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存与分享均不可用（设备不支持）')));
      }
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final picked = await PlatformFiles.pickTextFile();
    if (picked == null || !context.mounted) return;
    final (imported, errors) = PromptIo.decode(picked.content);
    if (imported.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('提示词无法导入'),
          content: Text(errors.isEmpty ? '文件里没有可导入的提示词' : errors.join('\n')),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
      return;
    }
    final existing =
        ref.read(promptsProvider).value ?? const <PromptTemplate>[];
    final (merged, added, skipped) = PromptIo.merge(existing, imported);
    await ref.read(promptsProvider.notifier).save(merged);
    if (!context.mounted) return;
    final message = StringBuffer('导入完成：新增 $added 条');
    if (skipped > 0) message.write('，跳过重复 $skipped 条');
    if (errors.isNotEmpty) message.write('，${errors.length} 条无效已跳过');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message.toString())));
  }

  void _edit(BuildContext context, WidgetRef ref, PromptTemplate? existing) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _PromptEditPage(existing: existing)),
    );
  }
}

class _PromptEditPage extends ConsumerStatefulWidget {
  const _PromptEditPage({this.existing});
  final PromptTemplate? existing;

  @override
  ConsumerState<_PromptEditPage> createState() => _PromptEditPageState();
}

class _PromptEditPageState extends ConsumerState<_PromptEditPage> {
  late final TextEditingController _title;
  late final TextEditingController _template;
  String? _configId;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.existing?.title ?? '');
    _template = TextEditingController(text: widget.existing?.template ?? '');
    _configId = widget.existing?.configId;
  }

  @override
  void dispose() {
    _title.dispose();
    _template.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final template = _template.text.trim();
    if (title.isEmpty || template.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请填写标题与提示词内容')));
      return;
    }
    final prompts = <PromptTemplate>[
      ...(ref.read(promptsProvider).value ?? const <PromptTemplate>[]),
    ];
    final existing = widget.existing;
    if (existing == null) {
      prompts.add(
        PromptTemplate(
          id: 'prompt-${DateTime.now().millisecondsSinceEpoch}',
          title: title,
          template: template,
          sortOrder: prompts.length,
          configId: _configId,
        ),
      );
    } else if (existing.builtIn &&
        (title != existing.title || template != existing.template)) {
      // 内置模板内容改动另存为自定义副本，保留内置原版。
      prompts.add(
        PromptTemplate(
          id: 'prompt-${DateTime.now().millisecondsSinceEpoch}',
          title: title,
          template: template,
          favorite: existing.favorite,
          sortOrder: prompts.length,
          configId: _configId,
        ),
      );
    } else {
      final index = prompts.indexWhere((p) => p.id == existing.id);
      if (index >= 0) {
        prompts[index] = existing.copyWith(
          title: title,
          template: template,
          configId: _configId,
          clearConfigId: _configId == null,
        );
      }
    }
    await ref.read(promptsProvider.notifier).save(prompts);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null || existing.builtIn) return;
    final prompts = <PromptTemplate>[
      ...(ref.read(promptsProvider).value ?? const <PromptTemplate>[]),
    ]..removeWhere((p) => p.id == existing.id);
    await ref.read(promptsProvider.notifier).save(prompts);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final configs =
        ref.watch(aiConfigsProvider).value?.configs ?? const <AiConfig>[];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? '新增提示词' : '编辑提示词'),
        actions: [
          if (widget.existing != null && !widget.existing!.builtIn)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.danger),
              tooltip: '删除',
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(
              labelText: '标题',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          TextField(
            controller: _template,
            minLines: 4,
            maxLines: 10,
            decoration: const InputDecoration(
              labelText: '提示词内容',
              hintText:
                  '变量：{input} 输入、{word} 单词、{sentence} 整句、'
                  '{language} 语言、{level} 难度。如：用{language}讲解「{word}」',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            '默认模型',
            style: AppType.caption.copyWith(
              color: p.textTertiary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            children: [
              ChoiceChip(
                label: const Text('跟随默认'),
                selected: _configId == null,
                onSelected: (_) => setState(() => _configId = null),
              ),
              for (final config in configs)
                ChoiceChip(
                  label: Text('${config.name} · ${config.model}'),
                  selected: _configId == config.id,
                  onSelected: (_) => setState(() => _configId = config.id),
                ),
            ],
          ),
          if (configs.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: Text(
                '尚未配置 AI 服务，可先保存提示词，配置后再选模型。',
                style: AppType.caption.copyWith(color: p.textTertiary),
              ),
            ),
          const SizedBox(height: AppSpace.xl),
          FilledButton(onPressed: _save, child: const Text('保存')),
        ],
      ),
    );
  }
}
