import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_client.dart';
import '../ai/ai_models.dart';
import '../design_tokens.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';
import '../widgets/glass.dart';
import 'ai_settings_page.dart';

/// AI 助手对话页（BYOK）：流式输出、停止生成、重新生成、复制、
/// 继续追问、会话历史。未配置 AI 时给出配置引导，词典功能不受影响。
class AiChatPage extends ConsumerStatefulWidget {
  const AiChatPage({
    super.key,
    this.initialPrompt,
    this.template,
    this.conversation,
  });

  /// 进入页面后自动发送的第一条消息（快捷提示词渲染结果等）。
  final String? initialPrompt;

  /// 来源提示词模板（决定默认模型配置）。
  final PromptTemplate? template;

  /// 打开已有会话。
  final Conversation? conversation;

  @override
  ConsumerState<AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends ConsumerState<AiChatPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  String _streamingText = '';
  bool _generating = false;
  String? _error;
  StreamSubscription<String>? _subscription;
  late String _conversationId;
  String? _configId;

  @override
  void initState() {
    super.initState();
    final existing = widget.conversation;
    if (existing != null) {
      _conversationId = existing.id;
      _configId = existing.configId;
      _messages.addAll(existing.messages);
    } else {
      _conversationId =
          'conv-${DateTime.now().millisecondsSinceEpoch}';
      _configId = widget.template?.configId;
    }
    final initial = widget.initialPrompt?.trim();
    if (initial != null && initial.isNotEmpty && existing == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(initial));
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  AiConfig? get _config =>
      ref.read(aiConfigsProvider).value?.byId(_configId);

  Future<void> _persist() async {
    final userMessages = _messages.where((m) => m.role == ChatRole.user);
    final title = userMessages.isEmpty
        ? '新对话'
        : userMessages.first.content.split('\n').first;
    await ref
        .read(conversationsProvider.notifier)
        .upsert(
          Conversation(
            id: _conversationId,
            title: title.length > 30 ? '${title.substring(0, 30)}…' : title,
            messages: [..._messages],
            updatedAt: DateTime.now(),
            configId: _configId,
          ),
        );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _generating) return;
    setState(() {
      _messages.add(
        ChatMessage(
          role: ChatRole.user,
          content: text,
          createdAt: DateTime.now(),
        ),
      );
      _error = null;
    });
    _controller.clear();
    _scrollToBottom();
    await _generate();
  }

  Future<void> _generate() async {
    final config = _config;
    if (config == null) {
      setState(() => _error = '尚未配置 AI 服务，请先在设置中添加（BYOK）。');
      await _persist();
      return;
    }
    final apiKey = await ref.read(aiKeyStoreProvider).read(config.id);
    if (apiKey == null || apiKey.isEmpty) {
      setState(() => _error = '该 AI 配置缺少 API Key，请到设置中补填。');
      await _persist();
      return;
    }
    setState(() {
      _generating = true;
      _streamingText = '';
      _error = null;
    });
    final client = createAiClient(config, apiKey);
    final requestMessages = [
      ChatMessage(
        role: ChatRole.system,
        content:
            '你是 Lexisle 词典的英语学习助手。用中文回答为主，'
            '英文例句附中文翻译，排版清晰克制，不编造词典数据。',
        createdAt: _epoch,
      ),
      ..._messages,
    ];
    final completer = Completer<void>();
    _subscription = client
        .streamChat(requestMessages)
        .listen(
          (delta) {
            if (!mounted) return;
            setState(() => _streamingText += delta);
            _scrollToBottom();
          },
          onError: (Object e) {
            if (!mounted) return;
            setState(() {
              _error = e is AiException ? e.message : 'AI 请求失败：$e';
              _generating = false;
            });
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
          cancelOnError: true,
        );
    await completer.future;
    if (!mounted) return;
    setState(() {
      if (_streamingText.trim().isNotEmpty) {
        _messages.add(
          ChatMessage(
            role: ChatRole.assistant,
            content: _streamingText,
            createdAt: DateTime.now(),
          ),
        );
      }
      _streamingText = '';
      _generating = false;
    });
    _scrollToBottom();
    await _persist();
  }

  static final _epoch = DateTime.fromMillisecondsSinceEpoch(0);

  void _stop() {
    _subscription?.cancel();
    setState(() {
      if (_streamingText.trim().isNotEmpty) {
        _messages.add(
          ChatMessage(
            role: ChatRole.assistant,
            content: _streamingText,
            createdAt: DateTime.now(),
          ),
        );
      }
      _streamingText = '';
      _generating = false;
    });
    _persist();
  }

  Future<void> _regenerate() async {
    if (_generating) return;
    setState(() {
      while (_messages.isNotEmpty &&
          _messages.last.role == ChatRole.assistant) {
        _messages.removeLast();
      }
      _error = null;
    });
    await _generate();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final configsState = ref.watch(aiConfigsProvider).value;
    final configured = configsState?.defaultConfig != null;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.pageMargin,
                AppSpace.sm,
                AppSpace.pageMargin,
                AppSpace.sm,
              ),
              child: Row(
                children: [
                  GlassIconButton(
                    icon: Icons.arrow_back,
                    tooltip: '返回',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI 助手',
                          style: AppType.sectionTitle.copyWith(
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          _config == null
                              ? '未配置 AI 服务'
                              : '${_config!.name} · ${_config!.model}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.caption.copyWith(
                            color: p.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GlassIconButton(
                    icon: Icons.history,
                    tooltip: '会话历史',
                    onPressed: _showHistory,
                  ),
                  const SizedBox(width: AppSpace.sm),
                  GlassIconButton(
                    icon: Icons.add_comment_outlined,
                    tooltip: '新对话',
                    onPressed: _newConversation,
                  ),
                ],
              ),
            ),
            Expanded(
              child: !configured && _messages.isEmpty
                  ? _unconfigured(context)
                  : _messageList(context),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.pageMargin,
                  0,
                  AppSpace.pageMargin,
                  AppSpace.sm,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 18,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Text(
                        _error!,
                        style: AppType.caption.copyWith(
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AiSettingsPage(),
                        ),
                      ),
                      child: const Text('去配置'),
                    ),
                  ],
                ),
              ),
            _composer(context),
          ],
        ),
      ),
    );
  }

  Widget _unconfigured(BuildContext context) {
    final p = Palette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome_outlined, size: 36, color: p.textTertiary),
            const SizedBox(height: AppSpace.md),
            Text(
              'AI 助手采用 BYOK 模式\n填入你自己的 API Key 即可使用\n未配置时，离线词典全部功能照常可用',
              textAlign: TextAlign.center,
              style: AppType.secondary.copyWith(
                color: p.textSecondary,
                height: 1.7,
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AiSettingsPage()),
              ),
              child: const Text('配置 AI 服务'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _messageList(BuildContext context) {
    final p = Palette.of(context);
    final showStreaming = _generating || _streamingText.isNotEmpty;
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.sm,
        AppSpace.pageMargin,
        AppSpace.lg,
      ),
      itemCount: _messages.length + (showStreaming ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == _messages.length) {
          return _assistantBubble(
            context,
            _streamingText.isEmpty ? '正在思考…' : _streamingText,
            streaming: true,
          );
        }
        final message = _messages[i];
        if (message.role == ChatRole.user) {
          return Align(
            alignment: Alignment.centerRight,
            child: Container(
              margin: const EdgeInsets.only(bottom: AppSpace.md, left: 48),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.lg,
                vertical: AppSpace.md,
              ),
              decoration: BoxDecoration(
                color: p.brandSoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: SelectableText(
                message.content,
                style: AppType.body.copyWith(color: p.textPrimary),
              ),
            ),
          );
        }
        return _assistantBubble(context, message.content);
      },
    );
  }

  Widget _assistantBubble(
    BuildContext context,
    String content, {
    bool streaming = false,
  }) {
    final p = Palette.of(context);
    final isLastAssistant =
        !streaming &&
        _messages.isNotEmpty &&
        _messages.last.role == ChatRole.assistant &&
        _messages.last.content == content;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md, right: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            content,
            style: AppType.body.copyWith(color: p.textPrimary, height: 1.65),
          ),
          if (!streaming)
            Row(
              children: [
                AppIconButton(
                  icon: Icons.copy_outlined,
                  tooltip: '复制',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: content));
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('已复制')));
                    }
                  },
                ),
                if (isLastAssistant)
                  AppIconButton(
                    icon: Icons.refresh,
                    tooltip: '重新生成',
                    onPressed: _regenerate,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _composer(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.sm,
        AppSpace.pageMargin,
        MediaQuery.paddingOf(context).bottom + AppSpace.md,
      ),
      child: GlassSurface(
        borderRadius: BorderRadius.circular(26),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: _send,
                style: AppType.body.copyWith(color: p.textPrimary),
                cursorColor: p.brand,
                decoration: InputDecoration(
                  hintText: '继续追问…',
                  hintStyle: AppType.body.copyWith(color: p.textTertiary),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 6),
              child: _generating
                  ? GlassIconButton(
                      icon: Icons.stop_circle_outlined,
                      tooltip: '停止生成',
                      color: AppColors.danger,
                      onPressed: _stop,
                    )
                  : GlassIconButton(
                      icon: Icons.arrow_upward,
                      tooltip: '发送',
                      color: p.brand,
                      onPressed: () => _send(_controller.text),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _newConversation() {
    _subscription?.cancel();
    setState(() {
      _conversationId = 'conv-${DateTime.now().millisecondsSinceEpoch}';
      _messages.clear();
      _streamingText = '';
      _generating = false;
      _error = null;
    });
  }

  void _showHistory() {
    final p = Palette.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Consumer(
        builder: (context, ref, _) {
          final conversations =
              ref.watch(conversationsProvider).value ?? const [];
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.7,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Text(
                      '会话历史',
                      style: AppType.sectionTitle.copyWith(
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  if (conversations.isEmpty)
                    const EmptyState(
                      icon: Icons.chat_bubble_outline,
                      text: '还没有 AI 会话',
                    )
                  else
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: conversations.length,
                        itemBuilder: (context, i) {
                          final c = conversations[i];
                          return ListTile(
                            title: Text(
                              c.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.bodySmall.copyWith(
                                color: p.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              '${c.messages.length} 条消息',
                              style: AppType.caption.copyWith(
                                color: p.textTertiary,
                              ),
                            ),
                            trailing: AppIconButton(
                              icon: Icons.delete_outline,
                              tooltip: '删除会话',
                              color: AppColors.danger,
                              onPressed: () => ref
                                  .read(conversationsProvider.notifier)
                                  .remove(c.id),
                            ),
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              _subscription?.cancel();
                              setState(() {
                                _conversationId = c.id;
                                _configId = c.configId;
                                _messages
                                  ..clear()
                                  ..addAll(c.messages);
                                _streamingText = '';
                                _generating = false;
                                _error = null;
                              });
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
