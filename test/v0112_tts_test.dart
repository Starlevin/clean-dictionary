import 'package:clean_dictionary/data/pronunciation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 0.11.2 任务 A：安卓离线 TTS 修正（Dart 侧）。
/// mock 平台通道系统边界，真实调用 Pronouncer：
/// 未安装/联网音色拒绝、en-AU 不冒充、voice_error/speak_error
/// 映射 error、原生 ttsError 旧 id 忽略新 id 记录、
/// 连续 speak utterance 序号递增、stop 后旧回调失效。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('lexisle/platform');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  // ignore: avoid_print
  void log(String s) => print('[v0112-tts] $s');

  /// 模拟原生 -> Dart 的方法调用（ttsError/ttsDone）。
  Future<void> nativeCall(String method, Map<String, Object?> args) async {
    await messenger.handlePlatformMessage(
      'lexisle/platform',
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
      (_) {},
    );
  }

  group('音色可用性三重过滤', () {
    test('ttsVoices 含 notInstalled en-GB：uk=false，不偷换 en-US', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'ttsVoices' => [
            {
              'name': 'en-gb-not-installed',
              'locale': 'en-GB',
              'network': false,
              'notInstalled': true,
            },
            {
              'name': 'en-us-local',
              'locale': 'en-US',
              'network': false,
              'notInstalled': false,
            },
          ],
          'speak' => 'missing',
          _ => null,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final p = Pronouncer();
      final avail = await p.voiceAvailability();
      log(
        'availability uk=${avail?.uk} us=${avail?.us} '
        '(en-GB notInstalled, en-US installed)',
      );
      expect(avail, isNotNull);
      expect(avail!.uk, isFalse, reason: '未安装 en-GB 不算可用');
      expect(avail.us, isTrue);

      // 英音发音仍请求 en-GB，绝不偷换成 en-US 音色冒充。
      final r = await p.pronounce('zebra', uk: true);
      final speakCall = calls.lastWhere((c) => c.method == 'speak');
      log(
        'pronounce zebra uk -> status=${r.status} kind=${r.kind} '
        'speakLocale=${(speakCall.arguments as Map)['locale']}',
      );
      expect((speakCall.arguments as Map)['locale'], 'en-GB');
      expect(r.status, SpeakStatus.missing);
      expect(r.kind, PronunciationKind.missing);
    });

    test('network 音色拒绝；en-AU 不冒充 en-GB/en-US', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'ttsVoices') {
          return [
            {
              'name': 'en-gb-network',
              'locale': 'en-GB',
              'network': true,
              'notInstalled': false,
            },
            {
              'name': 'en-au-local',
              'locale': 'en-AU',
              'network': false,
              'notInstalled': false,
            },
          ];
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final avail = await Pronouncer().voiceAvailability();
      log(
        'availability uk=${avail?.uk} us=${avail?.us} '
        '(en-GB network-only, en-AU installed)',
      );
      expect(avail!.uk, isFalse, reason: '需联网 en-GB 拒绝');
      expect(avail.us, isFalse, reason: 'en-AU 不冒充 en-US');

      // 纯逻辑同判：未安装 en-US 也不算可用。
      final pure = TtsVoiceAvailability.fromVoices(const [
        TtsVoice(
          name: 'x',
          localeTag: 'en-US',
          networkRequired: false,
          notInstalled: true,
        ),
      ]);
      log('pure availability us=${pure.us} (en-US notInstalled)');
      expect(pure.us, isFalse);
    });

    test('fromMap 缺 notInstalled 字段按已安装（兼容旧通道）', () {
      final v = TtsVoice.fromMap({
        'name': 'en-gb-x',
        'locale': 'en-GB',
        'network': false,
      });
      log('fromMap without notInstalled -> notInstalled=${v.notInstalled}');
      expect(v.notInstalled, isFalse);
      final ni = TtsVoice.fromMap({
        'name': 'en-gb-y',
        'locale': 'en-GB',
        'network': false,
        'notInstalled': true,
      });
      expect(ni.notInstalled, isTrue);
    });
  });

  group('speak 失败状态', () {
    test('voice_error / speak_error -> SpeakStatus.error，不报 ok', () async {
      var nextStatus = 'voice_error';
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'speak') return nextStatus;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final p = Pronouncer();
      final s1 = await p.speak('hello', uk: true);
      log('speak native=voice_error -> status=$s1');
      expect(s1, SpeakStatus.error);
      expect(s1, isNot(SpeakStatus.ok));

      nextStatus = 'speak_error';
      final s2 = await p.speak('hello', uk: false);
      log('speak native=speak_error -> status=$s2');
      expect(s2, SpeakStatus.error);

      // pronounce 路径同样透传 error（kind=missing，未发声）。
      final r = await p.pronounce('zebra', uk: false);
      log(
        'pronounce zebra us native=speak_error -> '
        'status=${r.status} kind=${r.kind}',
      );
      expect(r.status, SpeakStatus.error);
      expect(r.kind, PronunciationKind.missing);

      nextStatus = 'ok';
      expect(await p.speak('hello', uk: true), SpeakStatus.ok);
      nextStatus = 'missing';
      expect(await p.speak('hello', uk: true), SpeakStatus.missing);
      nextStatus = 'unavailable';
      expect(await p.speak('hello', uk: true), SpeakStatus.unavailable);
      log('speak ok/missing/unavailable mapping unchanged');
    });
  });

  group('utterance 序号与异步回调', () {
    test('连续 speak 序号递增；旧 ttsError 忽略、新 id 记录', () async {
      final speakArgs = <Map<dynamic, dynamic>>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'speak') {
          speakArgs.add(call.arguments as Map<dynamic, dynamic>);
          return 'ok';
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final p = Pronouncer();
      final errors = <(String, int)>[];
      p.onTtsError = (id, code) => errors.add((id, code));

      await p.speak('one', uk: true);
      await p.speak('two', uk: true);
      final ids = [for (final a in speakArgs) a['utteranceId']];
      log(
        'consecutive speak utteranceIds=$ids seq=${p.utteranceSeq} '
        'current=${p.currentUtteranceId}',
      );
      expect(ids, ['lexisle-tts-1', 'lexisle-tts-2']);
      expect(p.currentUtteranceId, 'lexisle-tts-2');

      // 旧请求（已被新音顶掉）的迟到错误：忽略，不记录不回调。
      await nativeCall('ttsError', {
        'utteranceId': 'lexisle-tts-1',
        'code': -3,
      });
      log(
        'stale ttsError lexisle-tts-1 -> lastTtsError=${p.lastTtsError} '
        'callbackCount=${errors.length}',
      );
      expect(p.lastTtsError, isNull);
      expect(errors, isEmpty);

      // 当前请求的错误：记录并回调。
      await nativeCall('ttsError', {
        'utteranceId': 'lexisle-tts-2',
        'code': -4,
      });
      log(
        'current ttsError lexisle-tts-2 code=-4 -> '
        'lastTtsError=${p.lastTtsError} callbackCount=${errors.length}',
      );
      expect(p.lastTtsError, (utteranceId: 'lexisle-tts-2', code: -4));
      expect(errors, [('lexisle-tts-2', -4)]);

      // 新 speak 清掉旧错误；ttsDone 只认当前 id。
      await p.speak('three', uk: false);
      expect(p.lastTtsError, isNull);
      await nativeCall('ttsDone', {'utteranceId': 'lexisle-tts-2'});
      expect(p.lastTtsDoneUtteranceId, isNull, reason: '旧 id 的 done 忽略');
      await nativeCall('ttsDone', {'utteranceId': 'lexisle-tts-3'});
      log(
        'ttsDone stale ignored, current recorded -> '
        'lastTtsDone=${p.lastTtsDoneUtteranceId}',
      );
      expect(p.lastTtsDoneUtteranceId, 'lexisle-tts-3');
    });

    test('stop 后旧回调失效（序号递增、当前 id 清空）', () async {
      final methods = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        methods.add(call.method);
        return call.method == 'speak' ? 'ok' : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final p = Pronouncer();
      await p.speak('hello', uk: true);
      final idBeforeStop = p.currentUtteranceId;
      final seqBeforeStop = p.utteranceSeq;
      await p.stop();
      log(
        'stop: id $idBeforeStop -> ${p.currentUtteranceId}, '
        'seq $seqBeforeStop -> ${p.utteranceSeq}, nativeCalls=$methods',
      );
      expect(methods, contains('stopAudio'));
      expect(p.currentUtteranceId, isNull);
      expect(p.utteranceSeq, seqBeforeStop + 1);

      await nativeCall('ttsError', {'utteranceId': idBeforeStop, 'code': -1});
      log(
        'ttsError after stop ($idBeforeStop) -> '
        'lastTtsError=${p.lastTtsError}',
      );
      expect(p.lastTtsError, isNull, reason: 'stop 前请求的迟到错误忽略');

      // stop 后再 speak，序号继续递增、不复用旧 id。
      await p.speak('again', uk: true);
      log('speak after stop -> current=${p.currentUtteranceId}');
      expect(p.currentUtteranceId, 'lexisle-tts-${seqBeforeStop + 2}');
    });
  });
}
