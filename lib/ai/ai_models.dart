// AI 服务（BYOK）数据模型。API Key 不在此处明文持久化，
// 只经 flutter_secure_storage 存取，见 ai_config_store.dart。

/// 服务商类型：OpenAI-compatible 优先，Claude / Gemini 原生适配。
enum AiProviderType { openAiCompatible, anthropic, gemini }

extension AiProviderTypeInfo on AiProviderType {
  String get label => switch (this) {
    AiProviderType.openAiCompatible => 'OpenAI 兼容接口',
    AiProviderType.anthropic => 'Claude（Anthropic）',
    AiProviderType.gemini => 'Gemini（Google）',
  };

  String get defaultBaseUrl => switch (this) {
    AiProviderType.openAiCompatible => 'https://api.openai.com/v1',
    AiProviderType.anthropic => 'https://api.anthropic.com',
    AiProviderType.gemini => 'https://generativelanguage.googleapis.com/v1beta',
  };

  String get defaultModel => switch (this) {
    AiProviderType.openAiCompatible => 'gpt-4o-mini',
    AiProviderType.anthropic => 'claude-sonnet-4-5',
    AiProviderType.gemini => 'gemini-2.5-flash',
  };
}

/// 一份 AI 配置（不含 Key 本身；Key 按 [id] 存安全存储）。
class AiConfig {
  const AiConfig({
    required this.id,
    required this.name,
    required this.type,
    required this.baseUrl,
    required this.model,
  });

  final String id;
  final String name;
  final AiProviderType type;
  final String baseUrl;
  final String model;

  AiConfig copyWith({
    String? name,
    AiProviderType? type,
    String? baseUrl,
    String? model,
  }) => AiConfig(
    id: id,
    name: name ?? this.name,
    type: type ?? this.type,
    baseUrl: baseUrl ?? this.baseUrl,
    model: model ?? this.model,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type.name,
    'baseUrl': baseUrl,
    'model': model,
  };

  factory AiConfig.fromJson(Map<String, dynamic> json) => AiConfig(
    id: json['id'] as String,
    name: json['name'] as String? ?? 'AI 服务',
    type: AiProviderType.values.firstWhere(
      (t) => t.name == json['type'],
      orElse: () => AiProviderType.openAiCompatible,
    ),
    baseUrl: json['baseUrl'] as String? ?? '',
    model: json['model'] as String? ?? '',
  );
}

enum ChatRole { system, user, assistant }

class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.content,
    required this.createdAt,
  });

  final ChatRole role;
  final String content;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'role': role.name,
    'content': content,
    'createdAt': createdAt.millisecondsSinceEpoch,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    role: ChatRole.values.firstWhere(
      (r) => r.name == json['role'],
      orElse: () => ChatRole.user,
    ),
    content: json['content'] as String? ?? '',
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      json['createdAt'] as int? ?? 0,
    ),
  );
}

/// 一次 AI 会话（本地持久化）。
class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    required this.messages,
    required this.updatedAt,
    this.configId,
  });

  final String id;
  final String title;
  final List<ChatMessage> messages;
  final DateTime updatedAt;

  /// 会话使用的 AI 配置 id（可为空，跟随默认）。
  final String? configId;

  Conversation copyWith({
    String? title,
    List<ChatMessage>? messages,
    DateTime? updatedAt,
    String? configId,
  }) => Conversation(
    id: id,
    title: title ?? this.title,
    messages: messages ?? this.messages,
    updatedAt: updatedAt ?? this.updatedAt,
    configId: configId ?? this.configId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'messages': [for (final m in messages) m.toJson()],
    'updatedAt': updatedAt.millisecondsSinceEpoch,
    'configId': configId,
  };

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
    id: json['id'] as String,
    title: json['title'] as String? ?? '新对话',
    messages: [
      for (final m in (json['messages'] as List? ?? const []))
        ChatMessage.fromJson(m as Map<String, dynamic>),
    ],
    updatedAt: DateTime.fromMillisecondsSinceEpoch(
      json['updatedAt'] as int? ?? 0,
    ),
    configId: json['configId'] as String?,
  );
}

/// 提示词模板变量（渲染时替换，管理页有说明）：
/// - {input}：用户当前输入原文；
/// - {word}：输入中的单词（多词输入取第一个词）；
/// - {sentence}：输入的整句（与 input 相同，语义更明确）；
/// - {language}：回答语言，默认「中文」；
/// - {level}：讲解难度，默认「通用」。
abstract final class PromptVariables {
  static const input = 'input';
  static const word = 'word';
  static const sentence = 'sentence';
  static const language = 'language';
  static const level = 'level';

  static const all = [input, word, sentence, language, level];

  static const descriptionsZh = {
    input: '用户当前输入原文',
    word: '输入中的单词（多词时取第一个）',
    sentence: '输入的整句',
    language: '回答语言（默认中文）',
    level: '讲解难度（默认通用）',
  };

  static const defaultLanguage = '中文';
  static const defaultLevel = '通用';
}

/// 快捷提示词模板。{input}/{word}/{sentence}/{language}/{level}
/// 占位符在渲染时替换（见 [PromptVariables]）；
/// 没有任何占位符时，用户输入会附在模板之后。
class PromptTemplate {
  const PromptTemplate({
    required this.id,
    required this.title,
    required this.template,
    this.builtIn = false,
    this.favorite = false,
    this.sortOrder = 0,
    this.configId,
  });

  final String id;
  final String title;
  final String template;
  final bool builtIn;
  final bool favorite;
  final int sortOrder;

  /// 该提示词默认使用的 AI 配置 id（可为空，跟随默认）。
  final String? configId;

  /// 模板里实际用到的变量名（不含花括号）。
  Set<String> get usedVariables => {
    for (final name in PromptVariables.all)
      if (template.contains('{$name}')) name,
  };

  /// 是否需要用户输入（用了 input/word/sentence 任一变量）。
  bool get needsInput =>
      template.contains('{input}') ||
      template.contains('{word}') ||
      template.contains('{sentence}');

  /// 渲染：替换全部已知变量。未显式传的变量按输入推导：
  /// word 取输入第一个词，sentence 取输入原文，
  /// language/level 用默认值。无任何占位符时把输入附在模板之后
  /// （保持旧行为）。
  String render(
    String input, {
    String? word,
    String? sentence,
    String language = PromptVariables.defaultLanguage,
    String level = PromptVariables.defaultLevel,
  }) {
    final trimmed = input.trim();
    final values = <String, String>{
      PromptVariables.input: trimmed,
      PromptVariables.word:
          word ?? (trimmed.isEmpty ? '' : trimmed.split(RegExp(r'\s+')).first),
      PromptVariables.sentence: sentence ?? trimmed,
      PromptVariables.language: language,
      PromptVariables.level: level,
    };
    if (usedVariables.isEmpty) {
      return trimmed.isEmpty ? template : '$template\n\n$trimmed';
    }
    var result = template;
    for (final entry in values.entries) {
      result = result.replaceAll('{${entry.key}}', entry.value);
    }
    return result;
  }

  PromptTemplate copyWith({
    String? title,
    String? template,
    bool? favorite,
    int? sortOrder,
    String? configId,
    bool clearConfigId = false,
  }) => PromptTemplate(
    id: id,
    title: title ?? this.title,
    template: template ?? this.template,
    builtIn: builtIn,
    favorite: favorite ?? this.favorite,
    sortOrder: sortOrder ?? this.sortOrder,
    configId: clearConfigId ? null : (configId ?? this.configId),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'template': template,
    'builtIn': builtIn,
    'favorite': favorite,
    'sortOrder': sortOrder,
    'configId': configId,
  };

  factory PromptTemplate.fromJson(Map<String, dynamic> json) => PromptTemplate(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    template: json['template'] as String? ?? '',
    builtIn: json['builtIn'] as bool? ?? false,
    favorite: json['favorite'] as bool? ?? false,
    sortOrder: json['sortOrder'] as int? ?? 0,
    configId: json['configId'] as String?,
  );
}
