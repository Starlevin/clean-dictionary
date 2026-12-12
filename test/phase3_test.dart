import 'dart:convert';
import 'dart:io';

import 'package:clean_dictionary/ai/ai_client.dart';
import 'package:clean_dictionary/ai/ai_models.dart';
import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/import_export.dart';
import 'package:clean_dictionary/data/input_router.dart';
import 'package:clean_dictionary/data/storage.dart';
import 'package:clean_dictionary/models/word_entry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('智能输入路由', () {
    test('单个英文单词直查词库', () {
      expect(InputRouter.classify('abandon'), InputKind.word);
      expect(InputRouter.classify("don't"), InputKind.word);
    });

    test('英文短语逐词对照', () {
      expect(InputRouter.classify('give up'), InputKind.phrase);
      expect(InputRouter.classify('in spite of'), InputKind.phrase);
    });

    test('英文长句走翻译解析入口', () {
      expect(
        InputRouter.classify(
          'The committee decided to postpone the meeting until next week.',
        ),
        InputKind.sentence,
      );
    });

    test('中文词语走汉英查询', () {
      expect(InputRouter.classify('放弃'), InputKind.chinese);
      expect(InputRouter.classify('能力'), InputKind.chinese);
    });

    test('自然语言问题走 AI', () {
      expect(
        InputRouter.classify('abandon 和 give up 有什么区别？'),
        InputKind.question,
      );
      expect(InputRouter.classify('帮我润色这段作文'), InputKind.question);
      expect(
        InputRouter.classify('What is the difference between affect and effect?'),
        InputKind.question,
      );
    });

    test('手动模式优先', () {
      expect(
        InputRouter.resolve('abandon', InputMode.ai),
        InputKind.question,
      );
      expect(
        InputRouter.resolve('放弃', InputMode.dictionary),
        InputKind.chinese,
      );
      expect(
        InputRouter.resolve('hello world', InputMode.translate),
        InputKind.sentence,
      );
    });
  });

  group('汉英反向索引', () {
    final dict = Dictionary.fromEntries(const [
      WordEntry(word: 'abandon', translation: 'vt. 放弃, 抛弃\nn. 放任', frq: 2182),
      WordEntry(word: 'give up', translation: 'vt. 放弃', frq: 500),
      WordEntry(word: 'ability', translation: 'n. 能力, 才能', frq: 500),
      WordEntry(word: 'capable', translation: 'adj. 有能力的', frq: 3000),
    ]);

    test('精确义项命中并按词频排序', () {
      final hits = dict.searchChinese('放弃');
      expect(hits.map((e) => e.word), ['give up', 'abandon']);
    });

    test('义项包含匹配', () {
      final hits = dict.searchChinese('能力');
      expect(hits.first.word, 'ability');
      expect(hits.map((e) => e.word), contains('capable'));
    });

    test('查不到返回空', () {
      expect(dict.searchChinese('量子纠缠'), isEmpty);
    });
  });

  group('生词本导入解析', () {
    test('CSV 取第一列、跳表头、去重', () {
      final result = parseImportCsv(
        'word,phonetic,translation\n'
        'abandon,əˈbændən,"vt. 放弃, 抛弃"\n'
        '"give up",,放弃\n'
        'abandon,,重复\n'
        '123,,无效\n',
      );
      expect(result.words, ['abandon', 'give up']);
      expect(result.skippedRows, 2);
    });

    test('TXT 每行取首词', () {
      final result = parseImportTxt(
        'abandon vt. 放弃\n'
        '1. perceive /pəˈsiːv/ 感觉\n'
        '纯中文行\n'
        'child n. 孩子\n',
      );
      expect(result.words, ['abandon', 'perceive', 'child']);
      expect(result.skippedRows, 1);
    });

    test('导出 CSV 可回导入', () {
      final csv = exportFavoritesCsv(const [
        WordEntry(word: 'abandon', translation: 'vt. 放弃, 抛弃', phonetic: 'əˈbændən'),
      ]);
      expect(parseImportCsv(csv).words, ['abandon']);
    });

    test('备份 JSON 往返且不含 Key', () {
      const backup = BackupData(
        favorites: ['abandon'],
        history: ['give'],
        preferUk: true,
        glassQuality: 2,
      );
      final encoded = backup.encode();
      expect(encoded.contains('api'), isFalse);
      final decoded = BackupData.tryDecode(encoded)!;
      expect(decoded.favorites, ['abandon']);
      expect(decoded.preferUk, isTrue);
      expect(BackupData.tryDecode('不是 json'), isNull);
    });
  });

  group('提示词存储', () {
    test('首次返回内置 8 类，保存后按序读回', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await Storage.open();
      expect(storage.prompts.length, 8);
      expect(storage.prompts.first.title, '深度查词');

      final custom = [
        ...storage.prompts,
        const PromptTemplate(
          id: 'custom-1',
          title: '我的提示词',
          template: '讲解 {input}',
          favorite: true,
          sortOrder: 99,
        ),
      ];
      await storage.savePrompts(custom);
      final reloaded = storage.prompts;
      expect(reloaded.length, 9);
      expect(reloaded.last.title, '我的提示词');
      expect(reloaded.last.favorite, isTrue);
    });

    test('模板渲染替换占位符', () {
      const prompt = PromptTemplate(
        id: 'x',
        title: 't',
        template: '讲解「{input}」',
      );
      expect(prompt.render('abandon'), '讲解「abandon」');
      const noPlaceholder = PromptTemplate(id: 'y', title: 't', template: '润色');
      expect(noPlaceholder.render('hello'), '润色\n\nhello');
    });
  });

  group('AI SSE 解析', () {
    test('OpenAI-compatible 增量', () {
      expect(
        openAiDeltaText('{"choices":[{"delta":{"content":"你好"}}]}'),
        '你好',
      );
      expect(openAiDeltaText('{"choices":[]}'), isNull);
      expect(openAiDeltaText('not json'), isNull);
    });

    test('Anthropic 增量', () {
      expect(
        anthropicDeltaText(
          '{"type":"content_block_delta","delta":{"type":"text_delta","text":"hi"}}',
        ),
        'hi',
      );
      expect(anthropicDeltaText('{"type":"ping"}'), isNull);
    });

    test('Gemini 增量', () {
      expect(
        geminiDeltaText(
          '{"candidates":[{"content":{"parts":[{"text":"a"},{"text":"b"}]}}]}',
        ),
        'ab',
      );
    });

    test('本地 mock server 流式对话（非真实服务验证）', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        expect(request.headers.value('authorization'), 'Bearer test-key');
        final body = await utf8.decoder.bind(request).join();
        expect(jsonDecode(body)['stream'], isTrue);
        request.response.headers.contentType = ContentType(
          'text',
          'event-stream',
        );
        request.response.add(
          utf8.encode('data: {"choices":[{"delta":{"content":"你"}}]}\n\n'),
        );
        request.response.add(
          utf8.encode('data: {"choices":[{"delta":{"content":"好"}}]}\n\n'),
        );
        request.response.add(utf8.encode('data: [DONE]\n\n'));
        await request.response.close();
      });

      final client = createAiClient(
        AiConfig(
          id: 'mock',
          name: 'mock',
          type: AiProviderType.openAiCompatible,
          baseUrl: 'http://127.0.0.1:${server.port}/v1',
          model: 'mock-model',
        ),
        'test-key',
      );
      final chunks = await client
          .streamChat([
            ChatMessage(
              role: ChatRole.user,
              content: 'hi',
              createdAt: DateTime.now(),
            ),
          ])
          .toList();
      expect(chunks.join(), '你好');
    });

    test('本地 mock server 错误状态给出友好提示', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        request.response.statusCode = 401;
        request.response.write('{"error":{"message":"bad key"}}');
        await request.response.close();
      });
      final client = createAiClient(
        AiConfig(
          id: 'mock',
          name: 'mock',
          type: AiProviderType.openAiCompatible,
          baseUrl: 'http://127.0.0.1:${server.port}/v1',
          model: 'mock-model',
        ),
        'wrong',
      );
      await expectLater(
        client.streamChat([
          ChatMessage(
            role: ChatRole.user,
            content: 'hi',
            createdAt: DateTime.now(),
          ),
        ]),
        emitsError(
          isA<AiException>().having(
            (e) => e.message,
            'message',
            contains('API Key'),
          ),
        ),
      );
    });
  });
}
