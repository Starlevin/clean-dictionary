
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

    test('基础版无 AI：问题句按汉英/逐词对照离线处理', () {
      expect(
        InputRouter.classify('abandon 和 give up 有什么区别？'),
        InputKind.chinese,
      );
      expect(InputRouter.classify('帮我润色这段作文'), InputKind.chinese);
      expect(
        InputRouter.classify(
          'What is the difference between affect and effect?',
        ),
        InputKind.sentence,
      );
    });

    test('手动模式优先', () {
      expect(
        InputRouter.resolve('abandon', InputMode.dictionary),
        InputKind.word,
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
        WordEntry(
          word: 'abandon',
          translation: 'vt. 放弃, 抛弃',
          phonetic: 'əˈbændən',
        ),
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

  group('旧 AI 设置迁移清理', () {
    test('启动时清除旧 AI/提示词存储键，保留生词与历史', () async {
      SharedPreferences.setMockInitialValues({
        'prompt_templates': '[]',
        'ai_configs': '[]',
        'ai_default_config_id': 'x',
        'ai_conversations': '[]',
        'favorites': '["abandon"]',
        'history': '["give"]',
      });
      final storage = await Storage.open();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('prompt_templates'), isFalse);
      expect(prefs.containsKey('ai_configs'), isFalse);
      expect(prefs.containsKey('ai_default_config_id'), isFalse);
      expect(prefs.containsKey('ai_conversations'), isFalse);
      expect(storage.favorites, ['abandon']);
      expect(storage.history, ['give']);
    });
  });
}
