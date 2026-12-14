/// 离线词库中的一条词条（字段与 assets/dict.json 对应）。
class WordEntry {
  const WordEntry({
    required this.word,
    required this.translation,
    this.phonetic,
    this.definition,
    this.exchange,
    this.tag,
    this.frq,
  });

  final String word;

  /// 中文释义，按词性分行，如 "vt. 放弃, 抛弃\nn. 放任"。
  final String translation;
  final String? phonetic;

  /// 英英释义，按词性分行。
  final String? definition;

  /// 词形变化，ECDICT 原始格式，如 "d:given/p:gave/i:giving/3:gives"。
  final String? exchange;

  /// 考试标签，空格分隔，如 "cet4 cet6 ky"。
  final String? tag;

  /// 词频排名，越小越常用。
  final int? frq;

  factory WordEntry.fromJson(Map<String, dynamic> json) => WordEntry(
    word: json['w'] as String,
    translation: json['t'] as String,
    phonetic: json['p'] as String?,
    definition: json['d'] as String?,
    exchange: json['x'] as String?,
    tag: json['tag'] as String?,
    frq: json['frq'] as int?,
  );

  /// 中文释义按词性分组：[(词性, 义项列表)]。
  List<(String, List<String>)> get senseGroups {
    final groups = <(String, List<String>)>[];
    for (final line in translation.split('\n')) {
      final m = RegExp(r'^([a-z]+)\.\s*(.*)$').firstMatch(line);
      if (m != null) {
        groups.add((m.group(1)!, m.group(2)!.split(', ')));
      } else if (line.trim().isNotEmpty) {
        groups.add(('', line.split(', ')));
      }
    }
    return groups;
  }

  /// 一行简明义（联想列表用）。
  String get briefSense {
    final groups = senseGroups;
    if (groups.isEmpty) return translation;
    final (pos, senses) = groups.first;
    final head = senses.take(3).join('；');
    return pos.isEmpty ? head : '$pos. $head';
  }

  /// 词形变化解析：[(中文名, 形式)]，全部展示可读形态名称，
  /// 不裸露 ECDICT exchange 代码（如 wanted 的 1:pd）。
  /// 代码表：p 过去式 / d 过去分词 / i 现在分词 / 3 第三人称单数 /
  /// s 复数 / r 比较级 / t 最高级 / 0 原形 / f 复数（变体）；
  /// 1 的值是本词形承担的形态代码串（pd=过去式+过去分词，
  /// s3=复数+第三人称单数等），逐字解码为可读名。
  List<(String, String)> get exchangeForms {
    const names = {
      'p': '过去式',
      'd': '过去分词',
      'i': '现在分词',
      '3': '第三人称单数',
      's': '复数',
      'r': '比较级',
      't': '最高级',
      '0': '原形',
      'f': '复数',
    };
    final raw = exchange;
    if (raw == null || raw.isEmpty) return const [];
    final forms = <(String, String)>[];
    for (final part in raw.split('/')) {
      final i = part.indexOf(':');
      if (i <= 0) continue;
      final code = part.substring(0, i);
      final form = part.substring(i + 1);
      if (form.isEmpty) continue;
      if (code == '1') {
        final readable = [
          for (final c in form.split(''))
            if (names[c] != null) names[c]!,
        ];
        if (readable.isNotEmpty) {
          forms.add(('本词形为', readable.join('、')));
        }
        continue;
      }
      final name = names[code];
      // 已知错误词形不展示（数据管线已排除，这里再兜底）。
      const badForms = {'feets', 'mader', 'gones', 'bthe', 'childrens'};
      if (name != null && form != word && !badForms.contains(form)) {
        forms.add((name, form));
      }
    }
    return forms;
  }

  /// 考试标签中文名。
  List<String> get tagLabels {
    const names = {
      'zk': '中考',
      'gk': '高考',
      'cet4': '四级',
      'cet6': '六级',
      'ky': '考研',
      'toefl': '托福',
      'ielts': '雅思',
      'gre': 'GRE',
    };
    final raw = tag;
    if (raw == null || raw.isEmpty) return const [];
    return [
      for (final t in raw.split(' '))
        if (names[t] != null) names[t]!,
    ];
  }
}
