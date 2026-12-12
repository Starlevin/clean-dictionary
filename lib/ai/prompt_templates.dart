import 'ai_models.dart';

/// 内置快捷提示词类别。首页默认显示前 4 个，其余经「更多」进入。
/// 用户可在提示词管理里收藏、排序、编辑副本与新增自定义。
abstract final class BuiltInPrompts {
  static const List<PromptTemplate> all = [
    PromptTemplate(
      id: 'builtin-deep-word',
      title: '深度查词',
      template:
          '请深度讲解英文单词或短语「{input}」：核心含义、词源或构词、常见搭配、'
          '易混词区别，并给出 2 个自然例句（附中文翻译）。用中文回答，排版清晰。',
      builtIn: true,
      sortOrder: 0,
    ),
    PromptTemplate(
      id: 'builtin-long-sentence',
      title: '长难句解析',
      template:
          '请解析这个英文长句：先给出准确中文翻译，再拆解句子结构（主干、从句、'
          '修饰成分），最后讲解关键语法点和生词。\n\n{input}',
      builtIn: true,
      sortOrder: 1,
    ),
    PromptTemplate(
      id: 'builtin-synonyms',
      title: '近义词辨析',
      template:
          '请辨析这些英文近义词的区别：语义侧重、感情色彩、搭配习惯和典型使用场景，'
          '每个词给一个例句。\n\n{input}',
      builtIn: true,
      sortOrder: 2,
    ),
    PromptTemplate(
      id: 'builtin-essay-polish',
      title: '作文润色',
      template:
          '请润色下面这段英文作文：保留原意，提升用词准确性和句式多样性，'
          '并逐条说明主要修改理由。先给润色后全文，再给修改说明。\n\n{input}',
      builtIn: true,
      sortOrder: 3,
    ),
    PromptTemplate(
      id: 'builtin-kaoyan',
      title: '考研英语',
      template:
          '以考研英语的标准讲解「{input}」：在考研真题中的常见考法、熟词僻义、'
          '固定搭配和记忆要点。用中文回答。',
      builtIn: true,
      sortOrder: 4,
    ),
    PromptTemplate(
      id: 'builtin-memory',
      title: '辅助记忆',
      template:
          '帮我记住英文单词「{input}」：给出词根词缀拆解、一个生动的联想记忆法，'
          '和一个能立刻用上的例句。',
      builtIn: true,
      sortOrder: 5,
    ),
    PromptTemplate(
      id: 'builtin-idiomatic',
      title: '地道表达',
      template:
          '下面这句中文/英文怎样表达更地道自然？请给出 2–3 种说法，'
          '并说明各自的语气和适用场合。\n\n{input}',
      builtIn: true,
      sortOrder: 6,
    ),
    PromptTemplate(
      id: 'builtin-grammar-fix',
      title: '语法纠错',
      template:
          '请检查下面这句英文的语法和用词错误：先给出改正后的句子，'
          '再逐条指出错误类型和正确用法。\n\n{input}',
      builtIn: true,
      sortOrder: 7,
    ),
  ];
}
