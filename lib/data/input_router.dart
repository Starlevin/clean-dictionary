/// 智能输入路由：本地规则判断查询类型，普通词典查询完全离线。
///
/// 分类优先级（自动模式）：
/// 1. 明确自然语言问题（含问句标记/疑问词）→ AI 助手
/// 2. 纯中文词语 → 汉英查询（本地反向索引）
/// 3. 单个英文单词 → 本地词库直查
/// 4. 英文短语（2–5 词）→ 词库逐词对照
/// 5. 英文长句 → 翻译及语法解析入口（有 AI 走 AI，无 AI 逐词对照）
enum InputKind {
  /// 单个英文单词，本地词库直查。
  word,

  /// 英文短语，词库逐词对照。
  phrase,

  /// 英文长句，翻译及语法解析入口。
  sentence,

  /// 中文词语，汉英查询。
  chinese,

  /// 明确自然语言问题，AI 助手模式。
  question,

  /// 空输入。
  empty,
}

/// 用户手动选择的模式；auto 表示按本地规则自动判断。
enum InputMode { auto, dictionary, translate, ai }

extension InputModeLabel on InputMode {
  String get label => switch (this) {
    InputMode.auto => '自动',
    InputMode.dictionary => '查词',
    InputMode.translate => '翻译',
    InputMode.ai => 'AI 助手',
  };
}

abstract final class InputRouter {
  static final _cjk = RegExp(r'[一-鿿]');
  static final _latinWord = RegExp(r"[A-Za-z][A-Za-z'-]*");

  /// 中文疑问/请求标记：出现即视为自然语言问题（而非汉英查词）。
  static const _zhQuestionMarks = [
    '为什么',
    '怎么',
    '如何',
    '什么意思',
    '什么区别',
    '区别',
    '帮我',
    '请问',
    '能不能',
    '可以吗',
    '解释一下',
    '分析一下',
    '润色',
    '改一下',
    '翻译一下这句',
    '这句话',
    '这段话',
    '作文',
    '语法',
  ];

  /// 英文疑问开头。
  static final _enQuestionStart = RegExp(
    r'^(what|why|how|when|where|which|who|whom|whose|can|could|would|should|is|are|do|does|did|explain|please)\b',
    caseSensitive: false,
  );

  static InputKind classify(String raw) {
    final input = raw.trim();
    if (input.isEmpty) return InputKind.empty;

    final hasCjk = _cjk.hasMatch(input);
    final latinWords = _latinWord.allMatches(input).length;
    final endsWithQuestion = input.endsWith('?') || input.endsWith('？');

    // 明确的自然语言问题：问号结尾且不是单个词，或含疑问/请求标记。
    if (endsWithQuestion && (hasCjk || latinWords >= 3)) {
      return InputKind.question;
    }
    if (hasCjk) {
      for (final mark in _zhQuestionMarks) {
        if (input.contains(mark) && input.length > mark.length + 1) {
          return InputKind.question;
        }
      }
      // 中文为主且较长、带英文句子，大概率是问题/请求。
      if (input.length >= 12 && latinWords >= 2) return InputKind.question;
      // 纯中文短词组 → 汉英查询。
      if (latinWords == 0) return InputKind.chinese;
      // 中英混排短输入：中文占主导按汉英，否则按问题处理更安全。
      return input.length <= 8 ? InputKind.chinese : InputKind.question;
    }

    if (_enQuestionStart.hasMatch(input) && latinWords >= 4) {
      return InputKind.question;
    }
    if (latinWords <= 1) return InputKind.word;
    // 长句判定：词数多或带句末标点且词数不少。
    final hasSentencePunct = RegExp(r'[.!;。！；]').hasMatch(input);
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
      InputMode.ai => InputKind.question,
      InputMode.translate =>
        auto == InputKind.chinese ? InputKind.chinese : InputKind.sentence,
      InputMode.dictionary => switch (auto) {
        InputKind.question || InputKind.sentence => InputKind.phrase,
        _ => auto,
      },
    };
  }
}
