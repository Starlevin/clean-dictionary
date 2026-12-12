import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_models.dart';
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
      appBar: AppBar(title: const Text('快捷提示词')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref, null),
        icon: const Icon(Icons.add),
        label: const Text('自定义提示词'),
      ),
      body: prompts.isEmpty
          ? const Center(
              child: EmptyState(icon: Icons.bolt_outlined, text: '还没有提示词'),
            )
          : ReorderableListView.builder(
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
                    icon: prompt.favorite ? Icons.star : Icons.star_border,
                    tooltip: prompt.favorite ? '取消收藏' : '收藏',
                    color: prompt.favorite ? p.brand : p.textTertiary,
                    onPressed: () {
                      final list = [...prompts];
                      list[i] = prompt.copyWith(favorite: !prompt.favorite);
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
                    style: AppType.caption.copyWith(color: p.textSecondary),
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
    );
  }

  void _edit(BuildContext context, WidgetRef ref, PromptTemplate? existing) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _PromptEditPage(existing: existing),
      ),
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
    final prompts = <PromptTemplate>[...(ref.read(promptsProvider).value ?? const <PromptTemplate>[])];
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
    final prompts = <PromptTemplate>[...(ref.read(promptsProvider).value ?? const <PromptTemplate>[])]
      ..removeWhere((p) => p.id == existing.id);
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
              hintText: '用 {input} 表示用户当前输入，如：请讲解「{input}」',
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
