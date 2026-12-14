import 'dart:convert';
import 'dart:io';

import 'package:clean_dictionary/data/dictionary.dart';
import 'package:clean_dictionary/data/examples.dart';
import 'package:clean_dictionary/data/pronunciation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 0.11.0+13：真人双音合并、日常义修正、音标乱码清零、
/// 宿主组件到方法通道的参数/切换/降级（无真机时的离线验证）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('lexisle/platform');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('真人双音 10 对合并', () {
    const pairs = [
      'apple',
      'bank',
      'book',
      'computer',
      'he',
      'it',
      'more',
      'student',
      'teacher',
      'water',
    ];
    test('每词英美各一段且资产不同，署名许可齐全', () {
      for (final w in pairs) {
        final uk = humanClipFor(w, uk: true);
        final us = humanClipFor(w, uk: false);
        expect(uk, isNotNull, reason: '$w UK');
        expect(us, isNotNull, reason: '$w US');
        expect(uk!.asset, contains('En-uk-$w.ogg'));
        expect(us!.asset, contains('En-us-$w.ogg'));
        expect(uk.credit, contains('Shtooka'));
        expect(uk.license, 'CC BY 3.0 us');
        expect(us.credit, 'Dvortygirl');
        expect(us.license, 'CC BY-SA 3.0');
        expect(File(uk.asset).existsSync(), isTrue, reason: uk.asset);
        expect(File(us.asset).existsSync(), isTrue, reason: us.asset);
      }
    });

    test('manifest 33 条与匹配表逐条对应，文件存在', () {
      final manifest = jsonDecode(
        File('assets/audio/manifest.json').readAsStringSync(),
      ) as List;
      expect(manifest.length, 33);
      final assets = {for (final c in kHumanAudioClips) c.asset};
      for (final e in manifest) {
        final asset = 'assets/${e['asset']}';
        expect(assets, contains(asset), reason: asset);
        expect(File(asset).lengthSync(), e['bytes'], reason: asset);
      }
      final notice = File('assets/audio/NOTICE.txt').readAsStringSync();
      expect(notice, contains('En-uk-apple.ogg'));
      expect(notice, contains('En-us-water.ogg'));
    });

    test('record 名动与 tomato 未被覆盖', () {
      expect(
        humanClipFor('record', uk: false, pos: 'noun')!.asset,
        endsWith('En-us-record-noun.ogg'),
      );
      expect(
        humanClipFor('record', uk: false, pos: 'verb')!.asset,
        endsWith('En-us-record-verb.ogg'),
      );
      expect(
        humanClipFor('tomato', uk: true)!.asset,
        endsWith('GB-tomato-filtered.wav'),
      );
    });

    test('IT 不误读成 it：缩写不配真人录音，it 本词可配', () {
      expect(humanClipFor('IT', uk: false), isNull);
      expect(humanClipFor('IT', uk: true), isNull);
      expect(humanClipFor('WHO', uk: false), isNull);
      expect(humanClipFor('US', uk: false), isNull);
      expect(humanClipFor('it', uk: false), isNotNull);
      expect(humanClipFor('It', uk: false), isNotNull);
    });

    test('apple/more 英音播放器侧限响 0.75，其余 1.0', () {
      expect(humanClipFor('apple', uk: true)!.gain, 0.75);
      expect(humanClipFor('more', uk: true)!.gain, 0.75);
      expect(humanClipFor('apple', uk: false)!.gain, 1.0);
      expect(humanClipFor('bank', uk: true)!.gain, 1.0);
    });
  });

  group('通道参数/快速切换/降级（宿主 mock，精简日志）', () {
    late List<MethodCall> calls;
    late Pronouncer pronouncer;
    String speakReply = 'ok';

    setUp(() {
      calls = [];
      speakReply = 'ok';
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'playAsset' => 'ok',
          'speak' => speakReply,
          _ => null,
        };
      });
      pronouncer = Pronouncer();
    });
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('英美快速切换：资产与 volume 参数逐次正确', () async {
      final log = <String>[];
      for (final (word, uk) in [
        ('apple', true),
        ('apple', false),
        ('more', true),
        ('water', false),
        ('record', false),
      ]) {
        final r = await pronouncer.pronounce(
          word,
          uk: uk,
          pos: word == 'record' ? 'verb' : null,
        );
        final a = calls.last.arguments as Map;
        log.add('$word uk=$uk -> ${calls.last.method} ${a['asset']} '
            'volume=${a['volume']} kind=${r.kind.name}');
        expect(r.kind, PronunciationKind.human);
      }
      // ignore: avoid_print
      print(log.join('\n'));
      expect((calls[0].arguments as Map)['volume'], 0.75);
      expect((calls[1].arguments as Map)['volume'], 1.0);
      expect((calls[2].arguments as Map)['volume'], 0.75);
    });

    test('IT 走 TTS 逐字母，不播 it 真人音', () async {
      final r = await pronouncer.pronounce('IT', uk: false);
      expect(calls.single.method, 'speak');
      expect((calls.single.arguments as Map)['text'], 'I T');
      expect(r.kind, PronunciationKind.tts);
    });

    test('无离线语音降级：missing 不偷换口音', () async {
      speakReply = 'missing';
      final r = await pronouncer.pronounce('banana', uk: true);
      expect(r.kind, PronunciationKind.missing);
      expect(calls.single.method, 'speak');
      expect((calls.single.arguments as Map)['locale'], 'en-GB');
    });
  });

  group('日常义修正（随包 dict.json 实测）', () {
    late Dictionary dict;
    setUpAll(() {
      dict = Dictionary.fromJsonString(
        File('assets/dict.json').readAsStringSync(),
      );
    });

    test('抽验 13 词首义为现代常用义', () {
      final first = <String, String>{
        'where': '在哪里',
        'see': '看见',
        'down': '向下',
        'after': '在…之后',
        'with': '和',
        'him': '他（宾格）',
        'our': '我们的',
        'tell': '告诉',
        'in': '在…里面',
        'out': '出去',
        'give': '给',
        'good': '好的',
        'like': '喜欢',
      };
      first.forEach((w, expectFirst) {
        final e = dict.lookup(w).$1!;
        expect(e.translation.split('\n').first, contains(expectFirst),
            reason: w);
        expect(examplesFor(w), isNotEmpty, reason: '$w 例句');
      });
      // 英英首义不再是冷门义
      for (final bad in [
        ('where', 'Whether'),
        ('see', 'bishop'),
        ('down', 'feathers'),
        ('after', 'aft'),
        ('with', 'Withe'),
        ('him', 'Hem'),
        ('our', 'pl. of I'),
        ('tell', 'Swiss'),
        ('in', 'holding office'),
        ('out', 'baseball'),
        ('give', 'elasticity'),
        ('good', 'benefit'),
        ('like', 'similar kind'),
      ]) {
        final e = dict.lookup(bad.$1).$1!;
        expect(e.definition!.split('\n').first, isNot(contains(bad.$2)),
            reason: bad.$1);
      }
    });

    test('前125高频快检词首义抽查', () {
      for (final (w, s) in [
        ('but', '但是'),
        ('we', '我们'),
        ('would', '将会'),
        ('could', '能'),
        ('should', '应该'),
        ('just', '刚刚'),
        ('want', '想要'),
        ('look', '看'),
        ('well', '好'),
        ('many', '许多'),
        ('only', '只'),
        ('work', '工作'),
        ('back', '回来'),
        ('say', '说'),
        ('on', '在…上面'),
      ]) {
        final e = dict.lookup(w).$1!;
        expect(e.translation.split('\n').first, contains(s), reason: w);
      }
    });

    test('音标乱码清零：无 ^ ?@ 反斜杠', () {
      final raw = jsonDecode(File('assets/dict.json').readAsStringSync())
          as List;
      var bad = 0;
      for (final e in raw) {
        final p = (e['p'] as String?) ?? '';
        if (p.contains('^') || p.contains('?') || p.contains('@') ||
            p.contains(r'\')) {
          bad++;
        }
      }
      expect(bad, 0);
      expect(dict.lookup('god').$1!.phonetic, 'ɡɔd');
      expect(dict.lookup('linguistic').$1!.phonetic, contains('ɡ'));
      expect(dict.lookup('telegram').$1!.phonetic, contains('ɡ'));
    });
  });
}
