import 'dart:convert';

import 'ai_models.dart';

/// 快捷提示词导入/导出（JSON 文件）。
///
/// 导出格式：
/// ```json
/// {"type":"lexisle-prompts","version":1,"prompts":[
///   {"title":"…","template":"…{word}…","favorite":false}]}
/// ```
/// 不导出 id / builtIn / configId（设备相关、无可移植性），
/// 导入时一律生成新 id、builtIn=false、configId=null。
/// 导入也接受裸数组 `[{title,template}, …]`。
abstract final class PromptIo {
  static const formatType = 'lexisle-prompts';
  static const formatVersion = 1;
  static const maxPrompts = 200;
  static const maxTitleLength = 60;
  static const maxTemplateLength = 4000;

  static String encode(List<PromptTemplate> prompts) {
    return const JsonEncoder.withIndent('  ').convert({
      'type': formatType,
      'version': formatVersion,
      'prompts': [
        for (final p in prompts)
          {'title': p.title, 'template': p.template, 'favorite': p.favorite},
      ],
    });
  }

  /// 解析并校验。返回 (有效提示词, 错误列表)：
  /// 单条非法（缺标题/内容、超长）跳过并记一条错误，
  /// 整体非法（不是 JSON、结构不对、版本不支持）返回空列表 + 错误。
  /// [idSeed] 保证同一毫秒批量导入 id 不冲突。
  static (List<PromptTemplate>, List<String>) decode(
    String text, {
    int? idSeed,
  }) {
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      return (const [], ['不是合法的 JSON']);
    }

    final List<dynamic> items;
    if (decoded is List) {
      items = decoded;
    } else if (decoded is Map) {
      final type = decoded['type'];
      if (type != null && type != formatType) {
        return (const [], ['不是 Lexisle 提示词文件（type=$type）']);
      }
      final version = decoded['version'];
      if (version is num && version.toInt() > formatVersion) {
        return (const [], ['提示词文件版本 ${version.toInt()} 不受支持']);
      }
      final raw = decoded['prompts'];
      if (raw is! List) return (const [], ['缺少 prompts 列表']);
      items = raw;
    } else {
      return (const [], ['提示词文件结构不正确']);
    }

    if (items.isEmpty) return (const [], ['文件里没有提示词']);
    if (items.length > maxPrompts) {
      return (const [], ['提示词数量 ${items.length} 超过上限 $maxPrompts']);
    }

    final seed = idSeed ?? DateTime.now().millisecondsSinceEpoch;
    final prompts = <PromptTemplate>[];
    final errors = <String>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final label = '第 ${i + 1} 条';
      if (item is! Map) {
        errors.add('$label：不是对象，已跳过');
        continue;
      }
      final title = item['title'];
      final template = item['template'];
      if (title is! String || title.trim().isEmpty) {
        errors.add('$label：缺少标题，已跳过');
        continue;
      }
      if (template is! String || template.trim().isEmpty) {
        errors.add('$label「${title.trim()}」：缺少内容，已跳过');
        continue;
      }
      if (title.trim().length > maxTitleLength) {
        errors.add('$label：标题超过 $maxTitleLength 字，已跳过');
        continue;
      }
      if (template.length > maxTemplateLength) {
        errors.add('$label「${title.trim()}」：内容超过 $maxTemplateLength 字，已跳过');
        continue;
      }
      prompts.add(
        PromptTemplate(
          id: 'prompt-import-$seed-${prompts.length}',
          title: title.trim(),
          template: template.trim(),
          favorite: item['favorite'] == true,
          sortOrder: prompts.length,
        ),
      );
    }
    if (prompts.isEmpty && errors.isEmpty) {
      errors.add('没有可导入的提示词');
    }
    return (prompts, errors);
  }

  /// 把导入的提示词合并进现有列表：标题+内容完全相同的跳过（去重），
  /// 其余追加到末尾。返回 (合并后列表, 实际新增数, 跳过重复数)。
  static (List<PromptTemplate>, int, int) merge(
    List<PromptTemplate> existing,
    List<PromptTemplate> imported,
  ) {
    final seen = {for (final p in existing) '${p.title}\u0000${p.template}'};
    final merged = [...existing];
    var added = 0;
    var skipped = 0;
    for (final p in imported) {
      if (!seen.add('${p.title}\u0000${p.template}')) {
        skipped++;
        continue;
      }
      merged.add(p);
      added++;
    }
    return (merged, added, skipped);
  }
}
