import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'ai_models.dart';

/// AI 服务适配层（BYOK）。三种适配器均走流式 SSE：
/// - OpenAI-compatible：POST {baseUrl}/chat/completions
/// - Anthropic 原生：POST {baseUrl}/v1/messages
/// - Gemini 原生：POST {baseUrl}/models/{model}:streamGenerateContent?alt=sse
///
/// API Key 只出现在请求头里，不写日志、不落盘（存取见 ai_config_store）。
class AiException implements Exception {
  AiException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract interface class AiClient {
  /// 流式输出增量文本；取消订阅即停止生成（底层请求随之取消）。
  Stream<String> streamChat(List<ChatMessage> messages);
}

AiClient createAiClient(AiConfig config, String apiKey, {Dio? dio}) {
  return switch (config.type) {
    AiProviderType.openAiCompatible => _OpenAiCompatibleClient(
      config,
      apiKey,
      dio: dio,
    ),
    AiProviderType.anthropic => _AnthropicClient(config, apiKey, dio: dio),
    AiProviderType.gemini => _GeminiClient(config, apiKey, dio: dio),
  };
}

String _trimSlash(String url) =>
    url.endsWith('/') ? url.substring(0, url.length - 1) : url;

/// SSE 行解析：从字节流得到 `data:` 载荷字符串序列（不含 [DONE]）。
Stream<String> sseDataPayloads(Stream<List<int>> bytes) async* {
  final lines = bytes
      .map((chunk) => chunk.toList())
      .transform(utf8.decoder)
      .transform(const LineSplitter());
  await for (final line in lines) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('data:')) continue;
    final payload = trimmed.substring(5).trim();
    if (payload.isEmpty || payload == '[DONE]') continue;
    yield payload;
  }
}

/// OpenAI-compatible 增量文本提取（纯函数，便于单元测试）。
String? openAiDeltaText(String payload) {
  try {
    final json = jsonDecode(payload) as Map<String, dynamic>;
    final choices = json['choices'] as List?;
    if (choices == null || choices.isEmpty) return null;
    final delta = (choices.first as Map)['delta'] as Map?;
    return delta?['content'] as String?;
  } catch (_) {
    return null;
  }
}

/// Anthropic Messages 增量文本提取。
String? anthropicDeltaText(String payload) {
  try {
    final json = jsonDecode(payload) as Map<String, dynamic>;
    if (json['type'] != 'content_block_delta') return null;
    final delta = json['delta'] as Map?;
    if (delta?['type'] != 'text_delta') return null;
    return delta?['text'] as String?;
  } catch (_) {
    return null;
  }
}

/// Gemini streamGenerateContent 增量文本提取。
String? geminiDeltaText(String payload) {
  try {
    final json = jsonDecode(payload) as Map<String, dynamic>;
    final candidates = json['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) return null;
    final content = (candidates.first as Map)['content'] as Map?;
    final parts = content?['parts'] as List?;
    if (parts == null) return null;
    final buffer = StringBuffer();
    for (final part in parts) {
      final text = (part as Map)['text'] as String?;
      if (text != null) buffer.write(text);
    }
    return buffer.isEmpty ? null : buffer.toString();
  } catch (_) {
    return null;
  }
}

abstract class _BaseClient implements AiClient {
  _BaseClient(this.config, this.apiKey, {Dio? dio})
    : _dio =
          dio ?? Dio(BaseOptions(connectTimeout: const Duration(seconds: 20)));

  final AiConfig config;
  final String apiKey;
  final Dio _dio;

  String get url;
  Map<String, String> get headers;
  Map<String, dynamic> body(List<ChatMessage> messages);
  String? extractDelta(String payload);

  @override
  Stream<String> streamChat(List<ChatMessage> messages) async* {
    final cancelToken = CancelToken();
    try {
      final response = await _dio.post<ResponseBody>(
        url,
        data: body(messages),
        cancelToken: cancelToken,
        options: Options(
          headers: headers,
          responseType: ResponseType.stream,
          // 非 2xx 也拿到流，自己读错误信息。
          validateStatus: (_) => true,
        ),
      );
      final status = response.statusCode ?? 0;
      final stream = response.data!.stream;
      if (status < 200 || status >= 300) {
        final text = await stream
            .map((c) => c.toList())
            .transform(utf8.decoder)
            .join();
        throw AiException(_friendlyError(status, text));
      }
      await for (final payload in sseDataPayloads(stream)) {
        final delta = extractDelta(payload);
        if (delta != null && delta.isNotEmpty) yield delta;
      }
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return;
      throw AiException(_friendlyDioError(e));
    } finally {
      if (!cancelToken.isCancelled) cancelToken.cancel();
    }
  }

  String _friendlyError(int status, String bodyText) {
    String? detail;
    try {
      final json = jsonDecode(bodyText);
      if (json is Map) {
        final error = json['error'];
        if (error is Map) detail = error['message'] as String?;
        detail ??= json['message'] as String?;
      }
    } catch (_) {
      // 非 JSON 错误体，忽略细节。
    }
    final base = switch (status) {
      401 || 403 => 'API Key 无效或没有权限，请检查 AI 服务配置',
      404 => '接口或模型不存在，请检查 Base URL 与模型名',
      429 => '请求过于频繁或额度不足（429）',
      >= 500 => 'AI 服务端错误（$status），稍后再试',
      _ => 'AI 请求失败（$status）',
    };
    return detail == null ? base : '$base：$detail';
  }

  String _friendlyDioError(DioException e) => switch (e.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout => '连接 AI 服务超时，请检查网络与 Base URL',
    DioExceptionType.connectionError => '无法连接 AI 服务，请检查网络与 Base URL',
    _ => 'AI 请求失败：${e.message ?? e.type.name}',
  };
}

class _OpenAiCompatibleClient extends _BaseClient {
  _OpenAiCompatibleClient(super.config, super.apiKey, {super.dio});

  @override
  String get url => '${_trimSlash(config.baseUrl)}/chat/completions';

  @override
  Map<String, String> get headers => {
    'Authorization': 'Bearer $apiKey',
    'Content-Type': 'application/json',
  };

  @override
  Map<String, dynamic> body(List<ChatMessage> messages) => {
    'model': config.model,
    'stream': true,
    'messages': [
      for (final m in messages) {'role': m.role.name, 'content': m.content},
    ],
  };

  @override
  String? extractDelta(String payload) => openAiDeltaText(payload);
}

class _AnthropicClient extends _BaseClient {
  _AnthropicClient(super.config, super.apiKey, {super.dio});

  @override
  String get url => '${_trimSlash(config.baseUrl)}/v1/messages';

  @override
  Map<String, String> get headers => {
    'x-api-key': apiKey,
    'anthropic-version': '2023-06-01',
    'Content-Type': 'application/json',
  };

  @override
  Map<String, dynamic> body(List<ChatMessage> messages) {
    final system = messages
        .where((m) => m.role == ChatRole.system)
        .map((m) => m.content)
        .join('\n');
    return {
      'model': config.model,
      'max_tokens': 4096,
      'stream': true,
      if (system.isNotEmpty) 'system': system,
      'messages': [
        for (final m in messages.where((m) => m.role != ChatRole.system))
          {'role': m.role.name, 'content': m.content},
      ],
    };
  }

  @override
  String? extractDelta(String payload) => anthropicDeltaText(payload);
}

class _GeminiClient extends _BaseClient {
  _GeminiClient(super.config, super.apiKey, {super.dio});

  @override
  String get url =>
      '${_trimSlash(config.baseUrl)}/models/${config.model}:streamGenerateContent?alt=sse';

  @override
  Map<String, String> get headers => {
    'x-goog-api-key': apiKey,
    'Content-Type': 'application/json',
  };

  @override
  Map<String, dynamic> body(List<ChatMessage> messages) {
    final system = messages
        .where((m) => m.role == ChatRole.system)
        .map((m) => m.content)
        .join('\n');
    return {
      if (system.isNotEmpty)
        'systemInstruction': {
          'parts': [
            {'text': system},
          ],
        },
      'contents': [
        for (final m in messages.where((m) => m.role != ChatRole.system))
          {
            'role': m.role == ChatRole.assistant ? 'model' : 'user',
            'parts': [
              {'text': m.content},
            ],
          },
      ],
    };
  }

  @override
  String? extractDelta(String payload) => geminiDeltaText(payload);
}
