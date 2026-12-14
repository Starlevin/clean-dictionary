import 'package:clean_dictionary/data/pronunciation.dart';
import 'package:flutter_test/flutter_test.dart';

/// TTS 离线音色判定：en-GB/en-US 必须各自有离线音色，
/// 联网音色拒绝，同一音色不冒充两种口音。
void main() {
  TtsVoice v(String locale, {bool network = false}) =>
      TtsVoice(name: 'v-$locale', localeTag: locale, networkRequired: network);

  group('TtsVoiceAvailability', () {
    test('英美离线音色都有', () {
      final a = TtsVoiceAvailability.fromVoices([v('en-GB'), v('en-US')]);
      expect(a.uk, isTrue);
      expect(a.us, isTrue);
    });

    test('只有美音时英音标缺失，不冒充', () {
      final a = TtsVoiceAvailability.fromVoices([v('en-US')]);
      expect(a.uk, isFalse);
      expect(a.us, isTrue);
      expect(a.forUk(true), isFalse);
    });

    test('联网音色拒绝：只有联网英音等于缺失', () {
      final a = TtsVoiceAvailability.fromVoices([
        v('en-GB', network: true),
        v('en-US'),
      ]);
      expect(a.uk, isFalse);
      expect(a.us, isTrue);
    });

    test('en 无地区 / en-AU 不冒充 en-GB 或 en-US', () {
      final a = TtsVoiceAvailability.fromVoices([v('en'), v('en-AU')]);
      expect(a.uk, isFalse);
      expect(a.us, isFalse);
    });

    test('大小写不敏感；空列表全缺失', () {
      final a = TtsVoiceAvailability.fromVoices([v('en-gb'), v('EN-us')]);
      expect(a.uk, isTrue);
      expect(a.us, isTrue);
      final empty = TtsVoiceAvailability.fromVoices(const []);
      expect(empty.uk, isFalse);
      expect(empty.us, isFalse);
    });

    test('fromMap 解析通道数据，缺 network 字段按需联网处理', () {
      final voice = TtsVoice.fromMap({
        'name': 'en-gb-x',
        'locale': 'en-GB',
        'network': false,
      });
      expect(voice.networkRequired, isFalse);
      final unknown = TtsVoice.fromMap({'name': 'x', 'locale': 'en-GB'});
      expect(unknown.networkRequired, isTrue);
    });
  });
}
