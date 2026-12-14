/// 输入路由：本地规则判断查询类型，全部离线（基础验收版无 AI）。
///
/// 分类（自动模式）：
/// 1. 中文为主 → 汉英查询（ECDICT 中文释义反向索引）
/// 2. 单个英文单词 → 本地词库直查（含词形还原）
/// 3. 英文短语（2–6 词）→ 先查短语条目，无条目逐词对照并明确提示
/// 4. 英文长句 → 逐词对照页（不是机器翻译，不编造整句译文）
enum InputKind {
  /// 单个英文单词，本地词库直查。
  word,

  /// 英文短语，词库短语条目或逐词对照。
  phrase,

  /// 英文长句，逐词对照。
  sentence,

  /// 中文词语，汉英查询。
  chinese,

  /// 空输入。
  empty,
}

/// 用户手动选择的模式；auto 表示按本地规则自动判断。
enum InputMode { auto, dictionary, translate }

extension InputModeLabel on InputMode {
  String get label => switch (this) {
    InputMode.auto => '自动',
    InputMode.dictionary => '查词',
    InputMode.translate => '翻译',
  };
}

abstract final class InputRouter {
  static final _cjk = RegExp(r'[一-鿿]');
  static final _latinWord = RegExp(r"[A-Za-z][A-Za-z'-]*");

  static InputKind classify(String raw) {
    final input = raw.trim();
    if (input.isEmpty) return InputKind.empty;

    final hasCjk = _cjk.hasMatch(input);
    final latinWords = _latinWord.allMatches(input).length;

    if (hasCjk) {
      // 纯中文或中文占主导的短输入 → 汉英查询；
      // 中英混排的长输入也先按汉英尝试（反查不到会明确提示无结果）。
      return InputKind.chinese;
    }

    if (latinWords <= 1) return InputKind.word;
    // 长句判定：词数多或带句末标点且词数不少。
    final hasSentencePunct = RegExp(r'[.!;。！；?？]').hasMatch(input);
    if (latinWords >= 7 || (hasSentencePunct && latinWords >= 5)) {
      return InputKind.sentence;
    }
    return InputKind.phrase;
  }

  /// 结合手动模式得出最终去向。手动模式优先于自动分类，
  /// 但查词模式下中文仍走汉英、长句仍走逐词对照（离线可用）。
  static InputKind resolve(String raw, InputMode mode) {
    final auto = classify(raw);
    if (auto == InputKind.empty) return auto;
    return switch (mode) {
      InputMode.auto => auto,
      InputMode.translate =>
        auto == InputKind.chinese ? InputKind.chinese : InputKind.sentence,
      InputMode.dictionary => switch (auto) {
        InputKind.sentence => InputKind.phrase,
        _ => auto,
      },
    };
  }
}
