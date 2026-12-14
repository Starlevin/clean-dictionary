import 'package:flutter/services.dart';

/// 发音与英美音标（基础验收版）。
///
/// 发音只用本机 TTS 离线音色：英音 en-GB / 美音 en-US 各自必须有
/// 对应离线音色才发声；需联网的音色（requireNetworkConnection）
/// 一律拒绝（本应用无 INTERNET 权限）；无对应音色时界面标明缺失，
/// 绝不把同一个音色冒充两种口音。
/// 原在线真人音频（dictionaryapi.dev）许可不明确，已下线；
/// 现随包 33 段 Commons/Lingua Libre 真人录音（21 拼写、11 双口音，美 22 英 11）（见 kHumanAudioClips），
/// 按词形+口音+词性精确匹配，缺音退同口音离线 TTS 并标明类型。

/// 引擎回报的一条音色。
class TtsVoice {
  const TtsVoice({
    required this.name,
    required this.localeTag,
    required this.networkRequired,
    this.notInstalled = false,
  });

  final String name;

  /// BCP-47 语言标签，如 en-GB / en-US。
  final String localeTag;

  /// 是否需要联网（true 的音色本应用拒绝使用）。
  final bool networkRequired;

  /// 音色数据未安装（原生 features 含 KEY_FEATURE_NOT_INSTALLED）。
  /// true 的音色本应用拒绝使用，也不跳系统下载（离线、不联网）。
  final bool notInstalled;

  factory TtsVoice.fromMap(Map<dynamic, dynamic> map) => TtsVoice(
    name: map['name'] as String? ?? '',
    localeTag: map['locale'] as String? ?? '',
    networkRequired: map['network'] as bool? ?? true,
    // 缺省 false（兼容）：通道与 Dart 同包升级，新版原生必回报此
    // 字段；旧通道无此字段时按已安装处理，避免误杀全部音色。
    // network 缺省则保守按需联网（旧字段语义不变）。
    notInstalled: map['notInstalled'] as bool? ?? false,
  );
}

/// en-GB / en-US 离线音色可用性（纯逻辑，可单元测试）。
class TtsVoiceAvailability {
  const TtsVoiceAvailability({required this.uk, required this.us});

  /// 是否有 en-GB 离线音色。
  final bool uk;

  /// 是否有 en-US 离线音色。
  final bool us;

  bool forUk(bool wantUk) => wantUk ? uk : us;

  /// 语言+地区都匹配、不需联网且音色数据已安装才算可用；
  /// en（无地区）或 en-AU 等不冒充 en-GB/en-US；
  /// 未安装音色不算可用，也不触发系统下载。
  factory TtsVoiceAvailability.fromVoices(List<TtsVoice> voices) {
    bool has(String tag) => voices.any(
      (v) =>
          !v.networkRequired &&
          !v.notInstalled &&
          v.localeTag.toLowerCase() == tag.toLowerCase(),
    );
    return TtsVoiceAvailability(uk: has('en-GB'), us: has('en-US'));
  }
}

/// 一次发音的结果。
enum SpeakStatus {
  /// 已用对应离线音色发声。
  ok,

  /// 无对应口音的离线音色，未发声（界面标明缺失）。
  missing,

  /// TTS 引擎不可用。
  unavailable,

  /// 有对应音色但播放失败：原生 setVoice 失败（voice_error）
  /// 或 speak 返回 ERROR（speak_error）。未发声，界面须提示
  /// （detail 页需处理此状态，不能静默）。
  error,
}

class Pronouncer {
  Pronouncer() {
    // 原生播放完成回调：清掉正在播放标记。播放不提前 stop，
    // 尾音完整播完后由原生 onCompletion 回调清理。
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'audioCompleted') {
        // 只清与完成资产一致的标记：连续点击时旧播放的完成回调
        // 迟到，不得清掉新播放的标记（更不打断新音）。
        final done = call.arguments;
        if (done is String && done.isNotEmpty) {
          if (_playingAsset == done) _playingAsset = null;
        } else {
          _playingAsset = null;
        }
      } else if (call.method == 'ttsError' || call.method == 'ttsDone') {
        // 原生 UtteranceProgressListener 异步回调。只处理当前
        // utterance 的：旧请求的迟到回调（已被新音 QUEUE_FLUSH
        // 顶掉或 stop 失效）一律忽略，不覆盖新请求状态。
        final args = call.arguments;
        final id = args is Map ? args['utteranceId'] as String? : null;
        if (id != null && id == _currentUtteranceId) {
          if (call.method == 'ttsError') {
            final code = args is Map ? args['code'] as int? ?? -1 : -1;
            _lastTtsError = (utteranceId: id, code: code);
            onTtsError?.call(id, code);
          } else {
            _lastTtsDoneUtteranceId = id;
          }
        }
      }
      return null;
    });
  }

  static const _channel = MethodChannel('lexisle/platform');

  TtsVoiceAvailability? _cachedAvailability;

  String? _playingAsset;

  /// 正在播放的真人录音资产路径；null = 没在播真人录音。
  String? get playingAsset => _playingAsset;

  /// TTS 请求序号：每次 speak 递增生成 utteranceId
  /// （lexisle-tts-N）；stop 时也递增，使旧回调失效。
  int _utteranceSeq = 0;

  /// 当前 TTS 请求的 utteranceId；stop 后为 null。
  String? _currentUtteranceId;

  /// 当前 TTS 请求序号（供界面/测试核对）。
  int get utteranceSeq => _utteranceSeq;

  /// 当前 TTS 请求的 utteranceId；无当前请求时 null。
  String? get currentUtteranceId => _currentUtteranceId;

  ({String utteranceId, int code})? _lastTtsError;

  /// 最近一次当前请求的异步 TTS 错误（原生 onError）；
  /// 新 speak 时清掉，旧请求迟到错误不写入。null = 无错误。
  ({String utteranceId, int code})? get lastTtsError => _lastTtsError;

  String? _lastTtsDoneUtteranceId;

  /// 最近一次当前请求正常播完的 utteranceId（原生 onDone）。
  String? get lastTtsDoneUtteranceId => _lastTtsDoneUtteranceId;

  /// 当前请求异步出错时的回调（界面可据此提示）；旧请求不触发。
  void Function(String utteranceId, int code)? onTtsError;

  /// 发音入口：先按词形+口音+词性精确匹配随包真人录音，
  /// 命中播真人音；未命中退同口音离线 TTS（读词形本身，
  /// 不退回原型）；TTS 也无对应音色则 missing 不发声。
  /// 新播放由原生侧先停旧音（单播放器 + TTS QUEUE_FLUSH），
  /// 连点不叠音、重播从头播。
  Future<PronounceResult> pronounce(
    String form, {
    required bool uk,
    String? pos,
  }) async {
    final clip = humanClipFor(form, uk: uk, pos: pos);
    if (clip != null) {
      try {
        final status = await _channel.invokeMethod<String>('playAsset', {
          'asset': clip.asset,
          'volume': clip.gain,
        });
        if (status == 'ok') {
          _playingAsset = clip.asset;
          return const PronounceResult(PronunciationKind.human, SpeakStatus.ok);
        }
      } catch (_) {
        // 资产播放失败：落到下方 TTS 回退并标 TTS，不冒充真人。
      }
      _playingAsset = null;
    }
    final trimmed = form.trim();
    // 全大写缩写不读成普通词：IT 逐字母读，不误读成 it。
    // record 无英音真人录音、退 TTS 时同形名/动无法靠单词本身
    // 消歧，用上下文短语朗读（the record 名词 / to record 动词）；
    // 这是系统合成，重音是否读对未真机核验，界面有标注。
    final ttsText = kAbbreviationForms.contains(trimmed)
        ? trimmed.split('').join(' ')
        : kLetterReadForms.contains(trimmed.toUpperCase())
        ? trimmed.toUpperCase().split('').join(' ')
        : trimmed.toLowerCase() == 'qr code'
        ? 'Q R code'
        : (trimmed.toLowerCase() == 'record' && pos == 'noun')
        ? 'the record'
        : (trimmed.toLowerCase() == 'record' && pos == 'verb')
        ? 'to record'
        : trimmed.toLowerCase();
    final status = await speak(ttsText, uk: uk);
    return PronounceResult(
      status == SpeakStatus.ok
          ? PronunciationKind.tts
          : PronunciationKind.missing,
      status,
    );
  }

  /// 停掉正在播放的真人录音与 TTS（切词/离开页面时可用）。
  Future<void> stop() async {
    _playingAsset = null;
    // 递增序号并清当前 id：stop 前请求的迟到 ttsError/ttsDone
    // 回调不再被当作当前请求处理。
    _utteranceSeq++;
    _currentUtteranceId = null;
    try {
      await _channel.invokeMethod<void>('stopAudio');
    } catch (_) {}
  }

  /// 查询引擎音色并判定 en-GB/en-US 离线可用性（结果缓存）。
  /// 通道不可用（测试/非 Android）时返回 null，表示未知。
  Future<TtsVoiceAvailability?> voiceAvailability() async {
    if (_cachedAvailability != null) return _cachedAvailability;
    try {
      final raw = await _channel.invokeListMethod<dynamic>('ttsVoices');
      if (raw == null) return null;
      final voices = [
        for (final v in raw)
          if (v is Map) TtsVoice.fromMap(v),
      ];
      return _cachedAvailability = TtsVoiceAvailability.fromVoices(voices);
    } catch (_) {
      return null;
    }
  }

  /// [uk] true = 英音（en-GB），false = 美音（en-US）。
  /// 经平台通道调 Android 本机 TextToSpeech，只选已安装的离线
  /// 音色；无对应音色返回 [SpeakStatus.missing] 且不发声、
  /// 不跳系统下载；setVoice/speak 失败返回 [SpeakStatus.error]。
  /// 每次请求生成递增 utteranceId，原生异步 onError/onDone
  /// 只认当前 id（见 [lastTtsError]）。
  Future<SpeakStatus> speak(String word, {required bool uk}) async {
    final utteranceId = 'lexisle-tts-${++_utteranceSeq}';
    _currentUtteranceId = utteranceId;
    _lastTtsError = null;
    try {
      final status = await _channel.invokeMethod<String>('speak', {
        'text': word,
        'locale': uk ? 'en-GB' : 'en-US',
        'utteranceId': utteranceId,
      });
      return switch (status) {
        'ok' => SpeakStatus.ok,
        'missing' => SpeakStatus.missing,
        'voice_error' || 'speak_error' => SpeakStatus.error,
        _ => SpeakStatus.unavailable,
      };
    } catch (_) {
      return SpeakStatus.unavailable;
    }
  }
}

/// 一段随包真人录音（Wikimedia Commons / Lingua Libre，逐条许可见
/// assets/audio/manifest.json 与 NOTICE.txt，设置「关于」可查）。
class HumanAudioClip {
  const HumanAudioClip({
    required this.word,
    required this.uk,
    required this.pos,
    required this.asset,
    required this.credit,
    required this.license,
    required this.licenseUrl,
    required this.source,
    required this.modifications,
    this.gain = 1.0,
  });

  /// 录音的词形本身（如 cats / walked），小写。
  final String word;

  /// true = en-GB，false = en-US。
  final bool uk;

  /// 'noun' / 'verb'；null = 不分词性。
  final String? pos;

  /// Flutter 资产路径。
  final String asset;
  final String credit;
  final String license;
  final String licenseUrl;
  final String source;
  final String modifications;

  /// 播放器侧音量增益（0–1）。apple/more 英音源响度比美音高约
  /// 10dB，英音温和限响 0.75，不改源音字节。
  final double gain;
}

/// 随包真人录音表（33 段：美 22、英 11，21 种拼写，11 词英美双口音）。与 assets/audio/manifest.json
/// 逐条对应，改动须同步 manifest / NOTICE 与设置页署名。
const List<HumanAudioClip> kHumanAudioClips = [
  HumanAudioClip(
    word: 'car',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-car.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-car.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'tomato',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-tomato.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-tomato.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'tomato',
    uk: true,
    pos: null,
    asset: 'assets/audio/GB-tomato-filtered.wav',
    credit: 'Celestianpower',
    license: 'Public domain (PD-self)',
    licenseUrl: '',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-tomato.ogg',
    modifications:
        'Public-domain source: DC removal 72 Hz highpass, conservative noise attenuation, keep 340–1270ms, edge fade, normalized peak, PCM16 mono 16kHz.',
  ),
  HumanAudioClip(
    word: 'cats',
    uk: false,
    pos: null,
    asset: 'assets/audio/LL-Q1860_(eng)-Persent101-cats.wav',
    credit: 'Persent101 (Lingua Libre)',
    license: 'CC BY-SA 4.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
    source:
        'https://commons.wikimedia.org/wiki/File:LL-Q1860_(eng)-Persent101-cats.wav',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'dogs',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-dogs.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-dogs.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'boxes',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-boxes.ogg',
    credit: 'TreeMama',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-boxes.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'walked',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-walked.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-walked.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'played',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-played.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-played.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'wanted',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-wanted.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-wanted.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'back',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-back.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-back.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'next',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-next.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-next.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'record',
    uk: false,
    pos: 'noun',
    asset: 'assets/audio/En-us-record-noun.ogg',
    credit: 'Dvortygirl',
    license: 'Public domain (PD-self)',
    licenseUrl: '',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-record-noun.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'record',
    uk: false,
    pos: 'verb',
    asset: 'assets/audio/En-us-record-verb.ogg',
    credit: 'Dvortygirl',
    license: 'Public domain (PD-self)',
    licenseUrl: '',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-record-verb.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'apple',
    uk: true,
    pos: null,
    asset: 'assets/audio/En-uk-apple.ogg',
    credit: 'Association Shtooka, Judith Franck',
    license: 'CC BY 3.0 us',
    licenseUrl: 'https://creativecommons.org/licenses/by/3.0/us/deed.en',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-apple.ogg',
    modifications: 'None — original file bytes',
    gain: 0.75,
  ),
  HumanAudioClip(
    word: 'apple',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-apple.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-apple.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'bank',
    uk: true,
    pos: null,
    asset: 'assets/audio/En-uk-bank.ogg',
    credit: 'Association Shtooka, Judith Franck',
    license: 'CC BY 3.0 us',
    licenseUrl: 'https://creativecommons.org/licenses/by/3.0/us/deed.en',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-bank.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'bank',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-bank.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-bank.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'book',
    uk: true,
    pos: null,
    asset: 'assets/audio/En-uk-book.ogg',
    credit: 'Association Shtooka, Judith Franck',
    license: 'CC BY 3.0 us',
    licenseUrl: 'https://creativecommons.org/licenses/by/3.0/us/deed.en',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-book.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'book',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-book.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-book.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'computer',
    uk: true,
    pos: null,
    asset: 'assets/audio/En-uk-computer.ogg',
    credit: 'Association Shtooka, Judith Franck',
    license: 'CC BY 3.0 us',
    licenseUrl: 'https://creativecommons.org/licenses/by/3.0/us/deed.en',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-computer.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'computer',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-computer.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-computer.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'he',
    uk: true,
    pos: null,
    asset: 'assets/audio/En-uk-he.ogg',
    credit: 'Association Shtooka, Judith Franck',
    license: 'CC BY 3.0 us',
    licenseUrl: 'https://creativecommons.org/licenses/by/3.0/us/deed.en',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-he.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'he',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-he.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-he.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'it',
    uk: true,
    pos: null,
    asset: 'assets/audio/En-uk-it.ogg',
    credit: 'Association Shtooka, Judith Franck',
    license: 'CC BY 3.0 us',
    licenseUrl: 'https://creativecommons.org/licenses/by/3.0/us/deed.en',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-it.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'it',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-it.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-it.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'more',
    uk: true,
    pos: null,
    asset: 'assets/audio/En-uk-more.ogg',
    credit: 'Association Shtooka, Judith Franck',
    license: 'CC BY 3.0 us',
    licenseUrl: 'https://creativecommons.org/licenses/by/3.0/us/deed.en',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-more.ogg',
    modifications: 'None — original file bytes',
    gain: 0.75,
  ),
  HumanAudioClip(
    word: 'more',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-more.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-more.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'student',
    uk: true,
    pos: null,
    asset: 'assets/audio/En-uk-student.ogg',
    credit: 'Association Shtooka, Judith Franck',
    license: 'CC BY 3.0 us',
    licenseUrl: 'https://creativecommons.org/licenses/by/3.0/us/deed.en',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-student.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'student',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-student.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-student.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'teacher',
    uk: true,
    pos: null,
    asset: 'assets/audio/En-uk-teacher.ogg',
    credit: 'Association Shtooka, Judith Franck',
    license: 'CC BY 3.0 us',
    licenseUrl: 'https://creativecommons.org/licenses/by/3.0/us/deed.en',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-teacher.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'teacher',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-teacher.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-teacher.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'water',
    uk: true,
    pos: null,
    asset: 'assets/audio/En-uk-water.ogg',
    credit: 'Association Shtooka, Judith Franck',
    license: 'CC BY 3.0 us',
    licenseUrl: 'https://creativecommons.org/licenses/by/3.0/us/deed.en',
    source: 'https://commons.wikimedia.org/wiki/File:En-uk-water.ogg',
    modifications: 'None — original file bytes',
  ),
  HumanAudioClip(
    word: 'water',
    uk: false,
    pos: null,
    asset: 'assets/audio/En-us-water.ogg',
    credit: 'Dvortygirl',
    license: 'CC BY-SA 3.0',
    licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
    source: 'https://commons.wikimedia.org/wiki/File:En-us-water.ogg',
    modifications: 'None — original file bytes',
  ),
];

/// 按原查询词形 + 口音 + 词性精确匹配真人录音。
///
/// 只认词形本身：查 cats 只配 cats 录音，绝不退回 cat 原型；
/// 口音必须一致（美音录音不冒充英音）；词性分读的词（record）
/// 必须给出词性才配，不猜。无匹配返回 null，调用方退同口音
/// 离线 TTS 并标明类型。
/// 全大写缩写词形：不配普通词真人录音（IT 不误读成 it），
/// TTS 逐字母读。
const Set<String> kAbbreviationForms = {'WHO', 'US', 'IT', 'URL', 'VPN', 'AI'};

/// 大小写不敏感逐字母读的缩写：url/vpn/ai 小写输入也逐字母读，
/// 不读成普通词（与 us/it 小写普通词不同）。
const Set<String> kLetterReadForms = {'URL', 'VPN', 'AI'};

HumanAudioClip? humanClipFor(String form, {required bool uk, String? pos}) {
  if (kAbbreviationForms.contains(form.trim())) return null;
  final f = form.trim().toLowerCase();
  for (final clip in kHumanAudioClips) {
    if (clip.word != f || clip.uk != uk) continue;
    if (clip.pos != null && clip.pos != pos) continue;
    if (clip.pos == null && pos != null && _posSensitiveForms.contains(f)) {
      continue;
    }
    return clip;
  }
  return null;
}

/// 有词性分读录音的词形：未给词性时不配任何一段。
final Set<String> _posSensitiveForms = {
  for (final c in kHumanAudioClips)
    if (c.pos != null) c.word,
};

/// 一次发音实际用的音源类型，界面据此标识，不冒充。
enum PronunciationKind {
  /// 随包真人录音。
  human,

  /// 本机离线 TTS 合成。
  tts,

  /// 无可用音源，未发声。
  missing,
}

/// 发音结果：类型 + 状态。
class PronounceResult {
  const PronounceResult(this.kind, this.status);
  final PronunciationKind kind;
  final SpeakStatus status;
}

/// 一条英美音标对照。[posLabel] 非空时是词性分读（如 record 名/动重音不同）。
class IpaVariant {
  const IpaVariant({this.posLabel, required this.uk, required this.us});

  /// 词性标签，如 'n.' / 'v.'；null = 不分词性。
  final String? posLabel;

  /// 英式 IPA（不含斜杠）。
  final String uk;

  /// 美式 IPA（不含斜杠）。
  final String us;
}

/// 手工核对的英美 IPA 差异表：只收录英美读法有实际差异的高频词
/// 与名/动重音不同的词。来源为通用音标知识，并参照 Wiktionary
/// （CC BY-SA）词条核对，署名见 README 与设置「关于」。
///
/// 表外词不冒充双口音：详情页只显示离线词库的单一音标并注明未区分；
/// 词库音标也缺失时明确标注缺失。
const Map<String, List<IpaVariant>> kIpaVariants = {
  // ---- 英美元音/重音差异高频词 ----
  'tomato': [IpaVariant(uk: 'təˈmɑːtəʊ', us: 'təˈmeɪtoʊ')],
  'banana': [IpaVariant(uk: 'bəˈnɑːnə', us: 'bəˈnænə')],
  'dance': [IpaVariant(uk: 'dɑːns', us: 'dæns')],
  'ask': [IpaVariant(uk: 'ɑːsk', us: 'æsk')],
  'class': [IpaVariant(uk: 'klɑːs', us: 'klæs')],
  'fast': [IpaVariant(uk: 'fɑːst', us: 'fæst')],
  'last': [IpaVariant(uk: 'lɑːst', us: 'læst')],
  'path': [IpaVariant(uk: 'pɑːθ', us: 'pæθ')],
  'bath': [IpaVariant(uk: 'bɑːθ', us: 'bæθ')],
  'grass': [IpaVariant(uk: 'ɡrɑːs', us: 'ɡræs')],
  "can't": [IpaVariant(uk: 'kɑːnt', us: 'kænt')],
  'half': [IpaVariant(uk: 'hɑːf', us: 'hæf')],
  'laugh': [IpaVariant(uk: 'lɑːf', us: 'læf')],
  'after': [IpaVariant(uk: 'ˈɑːftə', us: 'ˈæftər')],
  'answer': [IpaVariant(uk: 'ˈɑːnsə', us: 'ˈænsər')],
  'example': [IpaVariant(uk: 'ɪɡˈzɑːmpəl', us: 'ɪɡˈzæmpəl')],
  'plant': [IpaVariant(uk: 'plɑːnt', us: 'plænt')],
  'chance': [IpaVariant(uk: 'tʃɑːns', us: 'tʃæns')],
  'advantage': [IpaVariant(uk: 'ədˈvɑːntɪdʒ', us: 'ədˈvæntɪdʒ')],
  'schedule': [IpaVariant(uk: 'ˈʃedjuːl', us: 'ˈskedʒuːl')],
  'either': [IpaVariant(uk: 'ˈaɪðə', us: 'ˈiːðər')],
  'neither': [IpaVariant(uk: 'ˈnaɪðə', us: 'ˈniːðər')],
  'herb': [IpaVariant(uk: 'hɜːb', us: 'ɜːrb')],
  'leisure': [IpaVariant(uk: 'ˈleʒə', us: 'ˈliːʒər')],
  'mobile': [IpaVariant(uk: 'ˈməʊbaɪl', us: 'ˈmoʊbəl')],
  'advertisement': [IpaVariant(uk: 'ədˈvɜːtɪsmənt', us: 'ˌædvərˈtaɪzmənt')],
  'vitamin': [IpaVariant(uk: 'ˈvɪtəmɪn', us: 'ˈvaɪtəmɪn')],
  'privacy': [IpaVariant(uk: 'ˈprɪvəsi', us: 'ˈpraɪvəsi')],
  'dynasty': [IpaVariant(uk: 'ˈdɪnəsti', us: 'ˈdaɪnəsti')],
  'garage': [IpaVariant(uk: 'ˈɡærɑːʒ', us: 'ɡəˈrɑːʒ')],
  'cafe': [IpaVariant(uk: 'ˈkæfeɪ', us: 'kæˈfeɪ')],
  'ballet': [IpaVariant(uk: 'ˈbæleɪ', us: 'bæˈleɪ')],
  'debut': [IpaVariant(uk: 'ˈdeɪbjuː', us: 'deɪˈbjuː')],
  'vase': [IpaVariant(uk: 'vɑːz', us: 'veɪs')],
  'zebra': [IpaVariant(uk: 'ˈzebrə', us: 'ˈziːbrə')],
  'laboratory': [IpaVariant(uk: 'ləˈbɒrətəri', us: 'ˈlæbrətɔːri')],
  'secretary': [IpaVariant(uk: 'ˈsekrətri', us: 'ˈsekrəteri')],
  'dictionary': [IpaVariant(uk: 'ˈdɪkʃənri', us: 'ˈdɪkʃəneri')],
  'necessary': [IpaVariant(uk: 'ˈnesəsəri', us: 'ˈnesəseri')],
  'library': [IpaVariant(uk: 'ˈlaɪbrəri', us: 'ˈlaɪbreri')],
  'february': [IpaVariant(uk: 'ˈfebruəri', us: 'ˈfebrueri')],
  'military': [IpaVariant(uk: 'ˈmɪlɪtri', us: 'ˈmɪləteri')],
  'ordinary': [IpaVariant(uk: 'ˈɔːdənri', us: 'ˈɔːrdəneri')],
  'category': [IpaVariant(uk: 'ˈkætəɡəri', us: 'ˈkætəɡɔːri')],
  'history': [IpaVariant(uk: 'ˈhɪstri', us: 'ˈhɪstəri')],
  'weekend': [IpaVariant(uk: 'ˌwiːkˈend', us: 'ˈwiːkend')],
  'tuesday': [IpaVariant(uk: 'ˈtjuːzdeɪ', us: 'ˈtuːzdeɪ')],
  'news': [IpaVariant(uk: 'njuːz', us: 'nuːz')],
  'student': [IpaVariant(uk: 'ˈstjuːdənt', us: 'ˈstuːdənt')],
  'duty': [IpaVariant(uk: 'ˈdjuːti', us: 'ˈduːti')],
  'tube': [IpaVariant(uk: 'tjuːb', us: 'tuːb')],
  'assume': [IpaVariant(uk: 'əˈsjuːm', us: 'əˈsuːm')],
  'resume': [IpaVariant(uk: 'rɪˈzjuːm', us: 'rɪˈzuːm')],
  'clerk': [IpaVariant(uk: 'klɑːk', us: 'klɜːrk')],
  'derby': [IpaVariant(uk: 'ˈdɑːbi', us: 'ˈdɜːrbi')],
  'lieutenant': [IpaVariant(uk: 'lefˈtenənt', us: 'luːˈtenənt')],
  'buoy': [IpaVariant(uk: 'bɔɪ', us: 'ˈbuːi')],
  'glacier': [IpaVariant(uk: 'ˈɡlæsiə', us: 'ˈɡleɪʃər')],
  'scone': [IpaVariant(uk: 'skɒn', us: 'skoʊn')],
  'wrath': [IpaVariant(uk: 'rɒθ', us: 'ræθ')],
  'yogurt': [IpaVariant(uk: 'ˈjɒɡət', us: 'ˈjoʊɡərt')],
  'pasta': [IpaVariant(uk: 'ˈpæstə', us: 'ˈpɑːstə')],
  'taco': [IpaVariant(uk: 'ˈtækəʊ', us: 'ˈtɑːkoʊ')],
  'khaki': [IpaVariant(uk: 'ˈkɑːki', us: 'ˈkæki')],
  'lever': [IpaVariant(uk: 'ˈliːvə', us: 'ˈlevər')],
  'process': [IpaVariant(uk: 'ˈprəʊses', us: 'ˈprɑːses')],
  'hostile': [IpaVariant(uk: 'ˈhɒstaɪl', us: 'ˈhɑːstəl')],
  'missile': [IpaVariant(uk: 'ˈmɪsaɪl', us: 'ˈmɪsəl')],
  'fertile': [IpaVariant(uk: 'ˈfɜːtaɪl', us: 'ˈfɜːrtəl')],
  'futile': [IpaVariant(uk: 'ˈfjuːtaɪl', us: 'ˈfjuːtəl')],
  'fragile': [IpaVariant(uk: 'ˈfrædʒaɪl', us: 'ˈfrædʒəl')],
  // ---- 卷舌音 /ɒ/ 等系统差异的代表词 ----
  'water': [IpaVariant(uk: 'ˈwɔːtə', us: 'ˈwɔːtər')],
  'car': [IpaVariant(uk: 'kɑː', us: 'kɑːr')],
  'bird': [IpaVariant(uk: 'bɜːd', us: 'bɜːrd')],
  'work': [IpaVariant(uk: 'wɜːk', us: 'wɜːrk')],
  'first': [IpaVariant(uk: 'fɜːst', us: 'fɜːrst')],
  'learn': [IpaVariant(uk: 'lɜːn', us: 'lɜːrn')],
  'word': [IpaVariant(uk: 'wɜːd', us: 'wɜːrd')],
  'doctor': [IpaVariant(uk: 'ˈdɒktə', us: 'ˈdɑːktər')],
  'hot': [IpaVariant(uk: 'hɒt', us: 'hɑːt')],
  'stop': [IpaVariant(uk: 'stɒp', us: 'stɑːp')],
  'job': [IpaVariant(uk: 'dʒɒb', us: 'dʒɑːb')],
  'dog': [IpaVariant(uk: 'dɒɡ', us: 'dɔːɡ')],
  'coffee': [IpaVariant(uk: 'ˈkɒfi', us: 'ˈkɔːfi')],
  'often': [IpaVariant(uk: 'ˈɒfən', us: 'ˈɔːfən')],
  // ---- 词性分读（重音/读音随词性变化）----
  'record': [
    IpaVariant(posLabel: 'n.', uk: 'ˈrekɔːd', us: 'ˈrekərd'),
    IpaVariant(posLabel: 'v.', uk: 'rɪˈkɔːd', us: 'rɪˈkɔːrd'),
  ],
  'present': [
    IpaVariant(posLabel: 'n./adj.', uk: 'ˈprezənt', us: 'ˈprezənt'),
    IpaVariant(posLabel: 'v.', uk: 'prɪˈzent', us: 'prɪˈzent'),
  ],
  'produce': [
    IpaVariant(posLabel: 'v.', uk: 'prəˈdjuːs', us: 'prəˈduːs'),
    IpaVariant(posLabel: 'n.', uk: 'ˈprɒdjuːs', us: 'ˈprɑːduːs'),
  ],
  'object': [
    IpaVariant(posLabel: 'n.', uk: 'ˈɒbdʒɪkt', us: 'ˈɑːbdʒekt'),
    IpaVariant(posLabel: 'v.', uk: 'əbˈdʒekt', us: 'əbˈdʒekt'),
  ],
  'subject': [
    IpaVariant(posLabel: 'n./adj.', uk: 'ˈsʌbdʒɪkt', us: 'ˈsʌbdʒekt'),
    IpaVariant(posLabel: 'v.', uk: 'səbˈdʒekt', us: 'səbˈdʒekt'),
  ],
  'content': [
    IpaVariant(posLabel: 'n.', uk: 'ˈkɒntent', us: 'ˈkɑːntent'),
    IpaVariant(posLabel: 'adj.', uk: 'kənˈtent', us: 'kənˈtent'),
  ],
  'contract': [
    IpaVariant(posLabel: 'n.', uk: 'ˈkɒntrækt', us: 'ˈkɑːntrækt'),
    IpaVariant(posLabel: 'v.', uk: 'kənˈtrækt', us: 'kənˈtrækt'),
  ],
  'refuse': [
    IpaVariant(posLabel: 'v.', uk: 'rɪˈfjuːz', us: 'rɪˈfjuːz'),
    IpaVariant(posLabel: 'n.', uk: 'ˈrefjuːs', us: 'ˈrefjuːs'),
  ],
  'desert': [
    IpaVariant(posLabel: 'n.', uk: 'ˈdezət', us: 'ˈdezərt'),
    IpaVariant(posLabel: 'v.', uk: 'dɪˈzɜːt', us: 'dɪˈzɜːrt'),
  ],
  'minute': [
    IpaVariant(posLabel: 'n.', uk: 'ˈmɪnɪt', us: 'ˈmɪnɪt'),
    IpaVariant(posLabel: 'adj.', uk: 'maɪˈnjuːt', us: 'maɪˈnuːt'),
  ],
  'live': [
    IpaVariant(posLabel: 'v.', uk: 'lɪv', us: 'lɪv'),
    IpaVariant(posLabel: 'adj.', uk: 'laɪv', us: 'laɪv'),
  ],
  'read': [
    IpaVariant(posLabel: '原形', uk: 'riːd', us: 'riːd'),
    IpaVariant(posLabel: '过去式', uk: 'red', us: 'red'),
  ],
  'wind': [
    IpaVariant(posLabel: 'n.', uk: 'wɪnd', us: 'wɪnd'),
    IpaVariant(posLabel: 'v.', uk: 'waɪnd', us: 'waɪnd'),
  ],
  'close': [
    IpaVariant(posLabel: 'adj./adv.', uk: 'kləʊs', us: 'kloʊs'),
    IpaVariant(posLabel: 'v.', uk: 'kləʊz', us: 'kloʊz'),
  ],
  'lead': [
    IpaVariant(posLabel: 'v.', uk: 'liːd', us: 'liːd'),
    IpaVariant(posLabel: 'n.', uk: 'led', us: 'led'),
  ],
  'tear': [
    IpaVariant(posLabel: 'v.', uk: 'teə', us: 'ter'),
    IpaVariant(posLabel: 'n.', uk: 'tɪə', us: 'tɪr'),
  ],
  'bass': [
    IpaVariant(posLabel: 'n. 鱼', uk: 'bæs', us: 'bæs'),
    IpaVariant(posLabel: 'n. 低音', uk: 'beɪs', us: 'beɪs'),
  ],
  'dove': [
    IpaVariant(posLabel: 'n.', uk: 'dʌv', us: 'dʌv'),
    IpaVariant(posLabel: 'v. 过去式', uk: 'dəʊv', us: 'doʊv'),
  ],
  'wound': [
    IpaVariant(posLabel: 'n.', uk: 'wuːnd', us: 'wuːnd'),
    IpaVariant(posLabel: 'v. 过去式', uk: 'waʊnd', us: 'waʊnd'),
  ],
  'row': [
    IpaVariant(posLabel: 'n. 排', uk: 'rəʊ', us: 'roʊ'),
    IpaVariant(posLabel: 'n. 争吵', uk: 'raʊ', us: 'raʊ'),
  ],
  'bow': [
    IpaVariant(posLabel: 'v.', uk: 'baʊ', us: 'baʊ'),
    IpaVariant(posLabel: 'n. 蝴蝶结', uk: 'bəʊ', us: 'boʊ'),
  ],
  'use': [
    IpaVariant(posLabel: 'v.', uk: 'juːz', us: 'juːz'),
    IpaVariant(posLabel: 'n.', uk: 'juːs', us: 'juːs'),
  ],
  'house': [
    IpaVariant(posLabel: 'n.', uk: 'haʊs', us: 'haʊs'),
    IpaVariant(posLabel: 'v.', uk: 'haʊz', us: 'haʊz'),
  ],
  'excuse': [
    IpaVariant(posLabel: 'n.', uk: 'ɪkˈskjuːs', us: 'ɪkˈskjuːs'),
    IpaVariant(posLabel: 'v.', uk: 'ɪkˈskjuːz', us: 'ɪkˈskjuːz'),
  ],
  'address': [
    IpaVariant(posLabel: 'n.', uk: 'əˈdres', us: 'ˈædres'),
    IpaVariant(posLabel: 'v.', uk: 'əˈdres', us: 'əˈdres'),
  ],
  'increase': [
    IpaVariant(posLabel: 'n.', uk: 'ˈɪŋkriːs', us: 'ˈɪŋkriːs'),
    IpaVariant(posLabel: 'v.', uk: 'ɪnˈkriːs', us: 'ɪnˈkriːs'),
  ],
  'decrease': [
    IpaVariant(posLabel: 'n.', uk: 'ˈdiːkriːs', us: 'ˈdiːkriːs'),
    IpaVariant(posLabel: 'v.', uk: 'dɪˈkriːs', us: 'dɪˈkriːs'),
  ],
  'export': [
    IpaVariant(posLabel: 'n.', uk: 'ˈekspɔːt', us: 'ˈekspɔːrt'),
    IpaVariant(posLabel: 'v.', uk: 'ɪkˈspɔːt', us: 'ɪkˈspɔːrt'),
  ],
  'import': [
    IpaVariant(posLabel: 'n.', uk: 'ˈɪmpɔːt', us: 'ˈɪmpɔːrt'),
    IpaVariant(posLabel: 'v.', uk: 'ɪmˈpɔːt', us: 'ɪmˈpɔːrt'),
  ],
  'permit': [
    IpaVariant(posLabel: 'n.', uk: 'ˈpɜːmɪt', us: 'ˈpɜːrmɪt'),
    IpaVariant(posLabel: 'v.', uk: 'pəˈmɪt', us: 'pərˈmɪt'),
  ],
  'protest': [
    IpaVariant(posLabel: 'n.', uk: 'ˈprəʊtest', us: 'ˈproʊtest'),
    IpaVariant(posLabel: 'v.', uk: 'prəˈtest', us: 'proʊˈtest'),
  ],
  'rebel': [
    IpaVariant(posLabel: 'n.', uk: 'ˈrebəl', us: 'ˈrebəl'),
    IpaVariant(posLabel: 'v.', uk: 'rɪˈbel', us: 'rɪˈbel'),
  ],
  'suspect': [
    IpaVariant(posLabel: 'n.', uk: 'ˈsʌspekt', us: 'ˈsʌspekt'),
    IpaVariant(posLabel: 'v.', uk: 'səˈspekt', us: 'səˈspekt'),
  ],
  'conduct': [
    IpaVariant(posLabel: 'n.', uk: 'ˈkɒndʌkt', us: 'ˈkɑːndʌkt'),
    IpaVariant(posLabel: 'v.', uk: 'kənˈdʌkt', us: 'kənˈdʌkt'),
  ],
  'conflict': [
    IpaVariant(posLabel: 'n.', uk: 'ˈkɒnflɪkt', us: 'ˈkɑːnflɪkt'),
    IpaVariant(posLabel: 'v.', uk: 'kənˈflɪkt', us: 'kənˈflɪkt'),
  ],
  'contest': [
    IpaVariant(posLabel: 'n.', uk: 'ˈkɒntest', us: 'ˈkɑːntest'),
    IpaVariant(posLabel: 'v.', uk: 'kənˈtest', us: 'kənˈtest'),
  ],
  'convert': [
    IpaVariant(posLabel: 'n.', uk: 'ˈkɒnvɜːt', us: 'ˈkɑːnvɜːrt'),
    IpaVariant(posLabel: 'v.', uk: 'kənˈvɜːt', us: 'kənˈvɜːrt'),
  ],
  'perfect': [
    IpaVariant(posLabel: 'adj.', uk: 'ˈpɜːfɪkt', us: 'ˈpɜːrfɪkt'),
    IpaVariant(posLabel: 'v.', uk: 'pəˈfekt', us: 'pərˈfekt'),
  ],
  'separate': [
    IpaVariant(posLabel: 'adj.', uk: 'ˈseprət', us: 'ˈseprət'),
    IpaVariant(posLabel: 'v.', uk: 'ˈsepəreɪt', us: 'ˈsepəreɪt'),
  ],
  'deliberate': [
    IpaVariant(posLabel: 'adj.', uk: 'dɪˈlɪbərət', us: 'dɪˈlɪbərət'),
    IpaVariant(posLabel: 'v.', uk: 'dɪˈlɪbəreɪt', us: 'dɪˈlɪbəreɪt'),
  ],
  'estimate': [
    IpaVariant(posLabel: 'n.', uk: 'ˈestɪmət', us: 'ˈestɪmət'),
    IpaVariant(posLabel: 'v.', uk: 'ˈestɪmeɪt', us: 'ˈestɪmeɪt'),
  ],
  'graduate': [
    IpaVariant(posLabel: 'n.', uk: 'ˈɡrædʒuət', us: 'ˈɡrædʒuət'),
    IpaVariant(posLabel: 'v.', uk: 'ˈɡrædʒueɪt', us: 'ˈɡrædʒueɪt'),
  ],
  'moderate': [
    IpaVariant(posLabel: 'adj.', uk: 'ˈmɒdərət', us: 'ˈmɑːdərət'),
    IpaVariant(posLabel: 'v.', uk: 'ˈmɒdəreɪt', us: 'ˈmɑːdəreɪt'),
  ],
  'appropriate': [
    IpaVariant(posLabel: 'adj.', uk: 'əˈprəʊpriət', us: 'əˈproʊpriət'),
    IpaVariant(posLabel: 'v.', uk: 'əˈprəʊprieɪt', us: 'əˈproʊprieɪt'),
  ],
  'duplicate': [
    IpaVariant(posLabel: 'n./adj.', uk: 'ˈdjuːplɪkət', us: 'ˈduːplɪkət'),
    IpaVariant(posLabel: 'v.', uk: 'ˈdjuːplɪkeɪt', us: 'ˈduːplɪkeɪt'),
  ],
  'intimate': [
    IpaVariant(posLabel: 'adj.', uk: 'ˈɪntɪmət', us: 'ˈɪntɪmət'),
    IpaVariant(posLabel: 'v.', uk: 'ˈɪntɪmeɪt', us: 'ˈɪntɪmeɪt'),
  ],
  'elaborate': [
    IpaVariant(posLabel: 'adj.', uk: 'ɪˈlæbərət', us: 'ɪˈlæbərət'),
    IpaVariant(posLabel: 'v.', uk: 'ɪˈlæbəreɪt', us: 'ɪˈlæbəreɪt'),
  ],
  'project': [
    IpaVariant(posLabel: 'n.', uk: 'ˈprɒdʒekt', us: 'ˈprɑːdʒekt'),
    IpaVariant(posLabel: 'v.', uk: 'prəˈdʒekt', us: 'prəˈdʒekt'),
  ],
  'progress': [
    IpaVariant(posLabel: 'n.', uk: 'ˈprəʊɡres', us: 'ˈprɑːɡres'),
    IpaVariant(posLabel: 'v.', uk: 'prəˈɡres', us: 'prəˈɡres'),
  ],
};

/// 查英美音标对照；表外返回 null（调用方显示单一音标并注明未区分）。
List<IpaVariant>? ipaVariantsFor(String word) =>
    kIpaVariants[word.trim().toLowerCase()];
