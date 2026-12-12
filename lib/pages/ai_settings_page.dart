import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_models.dart';
import '../design_tokens.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';

/// AI 服务配置（BYOK）：多配置、默认模型、Key 安全存储。
/// Key 只存 flutter_secure_storage（系统钥匙串），不进备份与日志。
class AiSettingsPage extends ConsumerWidget {
  const AiSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final state = ref.watch(aiConfigsProvider).value;
    final configs = state?.configs ?? const <AiConfig>[];
    return Scaffold(
      appBar: AppBar(title: const Text('AI 服务')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editConfig(context, ref, null),
        icon: const Icon(Icons.add),
        label: const Text('添加配置'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.pageMargin,
              AppSpace.lg,
              AppSpace.pageMargin,
              AppSpace.md,
            ),
            child: Text(
              '使用你自己的 API Key（BYOK）。Key 保存在系统安全存储中，'
              '不会上传、不会进入数据备份。未配置时离线词典功能不受影响。',
              style: AppType.caption.copyWith(
                color: p.textSecondary,
                height: 1.6,
              ),
            ),
          ),
          if (configs.isEmpty)
            const EmptyState(
              icon: Icons.auto_awesome_outlined,
              text: '尚未配置 AI 服务\n点右下角添加 OpenAI 兼容接口、Claude 或 Gemini',
            ),
          for (final config in configs)
            ListTile(
              leading: Icon(
                state?.defaultId == config.id
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: state?.defaultId == config.id
                    ? p.brand
                    : p.textTertiary,
              ),
              title: Text(
                config.name,
                style: AppType.body.copyWith(color: p.textPrimary),
              ),
              subtitle: Text(
                '${config.type.label} · ${config.model}'
                '${state?.defaultId == config.id ? ' · 默认' : ''}',
                style: AppType.caption.copyWith(color: p.textSecondary),
              ),
              trailing: AppIconButton(
                icon: Icons.edit_outlined,
                tooltip: '编辑',
                onPressed: () => _editConfig(context, ref, config),
              ),
              onTap: () => ref
                  .read(aiConfigsProvider.notifier)
                  .save(configs, defaultId: config.id),
            ),
        ],
      ),
    );
  }

  void _editConfig(BuildContext context, WidgetRef ref, AiConfig? existing) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _AiConfigEditPage(existing: existing),
      ),
    );
  }
}

class _AiConfigEditPage extends ConsumerStatefulWidget {
  const _AiConfigEditPage({this.existing});
  final AiConfig? existing;

  @override
  ConsumerState<_AiConfigEditPage> createState() => _AiConfigEditPageState();
}

class _AiConfigEditPageState extends ConsumerState<_AiConfigEditPage> {
  late AiProviderType _type;
  late final TextEditingController _name;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  final _apiKey = TextEditingController();
  bool _hasStoredKey = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _type = existing?.type ?? AiProviderType.openAiCompatible;
    _name = TextEditingController(text: existing?.name ?? '');
    _baseUrl = TextEditingController(
      text: existing?.baseUrl ?? _type.defaultBaseUrl,
    );
    _model = TextEditingController(text: existing?.model ?? _type.defaultModel);
    if (existing != null) {
      ref.read(aiKeyStoreProvider).read(existing.id).then((key) {
        if (mounted && key != null && key.isNotEmpty) {
          setState(() => _hasStoredKey = true);
        }
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _model.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  void _onTypeChanged(AiProviderType type) {
    setState(() {
      // 仅当字段仍是旧类型默认值时才跟随切换，避免覆盖用户输入。
      if (_baseUrl.text == _type.defaultBaseUrl) {
        _baseUrl.text = type.defaultBaseUrl;
      }
      if (_model.text == _type.defaultModel) {
        _model.text = type.defaultModel;
      }
      _type = type;
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim().isEmpty ? _type.label : _name.text.trim();
    final baseUrl = _baseUrl.text.trim();
    final model = _model.text.trim();
    if (baseUrl.isEmpty || model.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请填写 Base URL 与模型名')));
      return;
    }
    setState(() => _saving = true);
    final existing = widget.existing;
    final config = AiConfig(
      id: existing?.id ??
          'ai-${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      type: _type,
      baseUrl: baseUrl,
      model: model,
    );
    final key = _apiKey.text.trim();
    if (key.isNotEmpty) {
      await ref.read(aiKeyStoreProvider).write(config.id, key);
    }
    final state = ref.read(aiConfigsProvider).value;
    final configs = [...(state?.configs ?? const <AiConfig>[])];
    final index = configs.indexWhere((c) => c.id == config.id);
    if (index >= 0) {
      configs[index] = config;
    } else {
      configs.add(config);
    }
    await ref
        .read(aiConfigsProvider.notifier)
        .save(configs, defaultId: state?.defaultId ?? config.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final state = ref.read(aiConfigsProvider).value;
    final configs = [...(state?.configs ?? const <AiConfig>[])]
      ..removeWhere((c) => c.id == existing.id);
    await ref.read(aiKeyStoreProvider).delete(existing.id);
    await ref
        .read(aiConfigsProvider.notifier)
        .save(
          configs,
          defaultId: state?.defaultId == existing.id
              ? (configs.isEmpty ? null : configs.first.id)
              : state?.defaultId,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? '添加 AI 配置' : '编辑 AI 配置'),
        actions: [
          if (widget.existing != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.danger),
              tooltip: '删除配置',
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          Text(
            '服务商类型',
            style: AppType.caption.copyWith(
              color: p.textTertiary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            children: [
              for (final type in AiProviderType.values)
                ChoiceChip(
                  label: Text(type.label),
                  selected: _type == type,
                  onSelected: (_) => _onTypeChanged(type),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          _field(_name, '名称', hint: '如：我的 OpenAI'),
          _field(_baseUrl, 'Base URL', hint: _type.defaultBaseUrl),
          _field(_model, '模型', hint: _type.defaultModel),
          _field(
            _apiKey,
            'API Key',
            hint: _hasStoredKey ? '已保存，留空表示不修改' : 'sk-…',
            obscure: true,
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            'Key 保存在系统安全存储（Android Keystore / iOS Keychain），'
            '不写入日志与数据备份。',
            style: AppType.caption.copyWith(color: p.textTertiary),
          ),
          const SizedBox(height: AppSpace.xl),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? '保存中…' : '保存'),
          ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    bool obscure = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.lg),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}
