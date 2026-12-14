import 'package:clean_dictionary/data/pronunciation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 真人录音接入：33 段匹配表、原型不冒充、缺音回退标记、
/// 切词/连点/重播/播完清理的 Dart 侧逻辑（mock 平台通道）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('lexisle/platform');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('匹配表（33 段全覆盖）', () {
    test('表内共 33 段：美 22、英 11、21 拼写、11 双口音', () {
      expect(kHumanAudioClips.length, 33);
      expect(kHumanAudioClips.where((c) => !c.uk).length, 22);
      expect(kHumanAudioClips.where((c) => c.uk).length, 11);
      expect(kHumanAudioClips.map((c) => c.word).toSet().length, 21);
      final both = kHumanAudioClips
          .map((c) => c.word)
          .toSet()
          .where(
            (w) =>
                kHumanAudioClips.any((c) => c.word == w && c.uk) &&
                kHumanAudioClips.any((c) => c.word == w && !c.uk),
          );
      expect(both.length, 11);
      for (final c in kHumanAudioClips) {
        expect(c.asset, startsWith('assets/audio/'), reason: c.word);
        expect(c.credit, isNotEmpty, reason: c.word);
        expect(c.license, isNotEmpty, reason: c.word);
        expect(c.source, startsWith('https://commons.wikimedia.org/'));
      }
    });

    test('逐段按词形+口音+词性命中', () {
      final cases = <(String, bool, String?, String)>[
        ('car', false, null, 'En-us-car.ogg'),
        ('tomato', false, null, 'En-us-tomato.ogg'),
        ('tomato', true, null, 'GB-tomato-filtered.wav'),
        ('cats', false, null, 'Persent101-cats.wav'),
        ('dogs', false, null, 'En-us-dogs.ogg'),
        ('boxes', false, null, 'En-us-boxes.ogg'),
        ('walked', false, null, 'En-us-walked.ogg'),
        ('played', false, null, 'En-us-played.ogg'),
        ('wanted', false, null, 'En-us-wanted.ogg'),
        ('back', false, null, 'En-us-back.ogg'),
        ('next', false, null, 'En-us-next.ogg'),
        ('record', false, 'noun', 'En-us-record-noun.ogg'),
        ('record', false, 'verb', 'En-us-record-verb.ogg'),
      ];
      expect(cases.length, 13); // 原 13 段逐段核对，新 20 段见 v0110_test
      for (final (word, uk, pos, file) in cases) {
        final clip = humanClipFor(word, uk: uk, pos: pos);
        expect(clip, isNotNull, reason: '$word uk=$uk pos=$pos');
        expect(clip!.asset, endsWith(file), reason: word);
      }
    });

    test('tomato 英美对照是两段不同录音', () {
      final us = humanClipFor('tomato', uk: false)!;
      final gb = humanClipFor('tomato', uk: true)!;
      expect(us.asset, isNot(gb.asset));
      expect(us.credit, isNot(gb.credit));
    });

    test('record 名/动分开，未给词性不猜', () {
      expect(
        humanClipFor('record', uk: false, pos: 'noun')!.asset,
        isNot(humanClipFor('record', uk: false, pos: 'verb')!.asset),
      );
      expect(humanClipFor('record', uk: false), isNull);
      expect(humanClipFor('record', uk: true, pos: 'noun'), isNull);
    });

    test('原型不冒充词形、词形不冒充原型', () {
      for (final proto in ['cat', 'dog', 'box', 'walk', 'play', 'want']) {
        expect(humanClipFor(proto, uk: false), isNull, reason: proto);
      }
      // 词形本身有真人音（不能退回原型 TTS 的前提）。
      for (final form in [
        'cats',
        'dogs',
        'boxes',
        'walked',
        'played',
        'wanted',
      ]) {
        expect(humanClipFor(form, uk: false), isNotNull, reason: form);
      }
    });

    test('口音不冒充：美音录音不配英音请求', () {
      for (final w in ['car', 'cats', 'dogs', 'boxes', 'walked', 'back']) {
        expect(humanClipFor(w, uk: true), isNull, reason: w);
      }
    });

    test('大小写/空白归一；表外词无录音', () {
      expect(humanClipFor(' Cats ', uk: false), isNotNull);
      expect(humanClipFor('banana', uk: false), isNull);
      expect(humanClipFor('banana', uk: true), isNull);
    });
  });

  group('播放器逻辑（mock 通道）', () {
    late List<MethodCall> calls;
    late Pronouncer pronouncer;
    String speakReply = 'ok';
    String playReply = 'ok';

    setUp(() {
      calls = [];
      speakReply = 'ok';
      playReply = 'ok';
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'playAsset' => playReply,
          'speak' => speakReply,
          _ => null,
        };
      });
      pronouncer = Pronouncer();
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    test('命中真人录音：播资产、标 human、不走 TTS', () async {
      final r = await pronouncer.pronounce('cats', uk: false);
      expect(r.kind, PronunciationKind.human);
      expect(r.status, SpeakStatus.ok);
      expect(calls.length, 1);
      expect(calls.single.method, 'playAsset');
      expect(
        (calls.single.arguments as Map)['asset'],
        endsWith('Persent101-cats.wav'),
      );
      expect(pronouncer.playingAsset, endsWith('Persent101-cats.wav'));
    });

    test('缺音退同口音 TTS：读词形本身、标 tts', () async {
      final r = await pronouncer.pronounce('cats', uk: true);
      expect(r.kind, PronunciationKind.tts);
      expect(calls.single.method, 'speak');
      final args = calls.single.arguments as Map;
      expect(args['text'], 'cats'); // 不退回 cat
      expect(args['locale'], 'en-GB');
    });

    test('无真人录音且 TTS 音色缺失：标 missing 不冒充', () async {
      speakReply = 'missing';
      final r = await pronouncer.pronounce('banana', uk: true);
      expect(r.kind, PronunciationKind.missing);
      expect(r.status, SpeakStatus.missing);
    });

    test('资产播放失败退 TTS 并标 tts，不冒充真人', () async {
      playReply = 'error';
      final r = await pronouncer.pronounce('car', uk: false);
      expect(r.kind, PronunciationKind.tts);
      expect(calls.map((c) => c.method), ['playAsset', 'speak']);
      expect(pronouncer.playingAsset, isNull);
    });

    test('切词：新播放取代旧播放（原生单播放器停旧）', () async {
      await pronouncer.pronounce('car', uk: false);
      await pronouncer.pronounce('dogs', uk: false);
      expect(calls.map((c) => c.method), ['playAsset', 'playAsset']);
      expect(
        (calls.last.arguments as Map)['asset'],
        endsWith('En-us-dogs.ogg'),
      );
      expect(pronouncer.playingAsset, endsWith('En-us-dogs.ogg'));
    });

    test('连点同一词：每次重播同一资产，不叠加不同音源', () async {
      await pronouncer.pronounce('tomato', uk: true);
      await pronouncer.pronounce('tomato', uk: true);
      await pronouncer.pronounce('tomato', uk: true);
      expect(calls.length, 3);
      for (final c in calls) {
        expect(c.method, 'playAsset');
        expect(
          (c.arguments as Map)['asset'],
          endsWith('GB-tomato-filtered.wav'),
        );
      }
    });

    test('真人切 TTS / TTS 切真人：通道顺序正确', () async {
      await pronouncer.pronounce('car', uk: false); // human
      await pronouncer.pronounce('car', uk: true); // GB 无录音 -> TTS
      await pronouncer.pronounce('tomato', uk: true); // human GB
      expect(calls.map((c) => c.method), ['playAsset', 'speak', 'playAsset']);
      expect((calls[1].arguments as Map)['locale'], 'en-GB');
    });

    test('播完回调清理 playingAsset（不提前 stop）', () async {
      await pronouncer.pronounce('next', uk: false);
      expect(pronouncer.playingAsset, isNotNull);
      // 模拟原生 onCompletion -> audioCompleted 回调。
      final data = const StandardMethodCodec().encodeMethodCall(
        const MethodCall('audioCompleted'),
      );
      await messenger.handlePlatformMessage('lexisle/platform', data, (_) {});
      expect(pronouncer.playingAsset, isNull);
      // 全程没有发 stopAudio（尾音不截断靠播完回调）。
      expect(calls.any((c) => c.method == 'stopAudio'), isFalse);
    });

    test('stop() 发 stopAudio 并清标记', () async {
      await pronouncer.pronounce('back', uk: false);
      await pronouncer.stop();
      expect(pronouncer.playingAsset, isNull);
      expect(calls.last.method, 'stopAudio');
    });

    test('record 按词性播不同资产', () async {
      await pronouncer.pronounce('record', uk: false, pos: 'noun');
      await pronouncer.pronounce('record', uk: false, pos: 'verb');
      expect((calls[0].arguments as Map)['asset'], endsWith('record-noun.ogg'));
      expect((calls[1].arguments as Map)['asset'], endsWith('record-verb.ogg'));
    });
  });
}
