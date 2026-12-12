import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../ai/ai_models.dart';
import '../ai/prompt_templates.dart';

/// 本地持久化：生词本、查词历史、设置。用 shared_preferences 存 JSON。
class Storage {
  Storage(this._prefs);

  final SharedPreferences _prefs;

  static Future<Storage> open() async =>
      Storage(await SharedPreferences.getInstance());

  static const _kFavorites = 'favorites';
  static const _kHistory = 'history';
  static const _kPreferUk = 'prefer_uk';
  static const _kGlassQuality = 'glass_quality';

  List<String> _readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).cast<String>();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeList(String key, List<String> value) =>
      _prefs.setString(key, jsonEncode(value));

  List<String> get favorites => _readList(_kFavorites);
  List<String> get history => _readList(_kHistory);

  /// 英音优先（true）还是美音优先（false），默认美音。
  bool get preferUk => _prefs.getBool(_kPreferUk) ?? false;
  Future<void> setPreferUk(bool value) => _prefs.setBool(_kPreferUk, value);

  /// 液态玻璃档位：0 关闭 / 1 标准 / 2 极致，默认标准。
  /// 第四阶段起外观配置是事实来源，这里保留作旧版本迁移与备份兼容。
  int get glassQuality => _prefs.getInt(_kGlassQuality) ?? 1;
  Future<void> setGlassQuality(int value) =>
      _prefs.setInt(_kGlassQuality, value);

  // ---- 外观配置与主题预设（JSON 字符串，结构见 appearance_config.dart） ----

  static const _kAppearance = 'appearance_state_v1';
  static const _kThemePresets = 'appearance_presets_v1';

  /// 外观状态 JSON（config + homeLayout + activePresetName），null = 未设置。
  String? get appearanceJson => _prefs.getString(_kAppearance);
  Future<void> saveAppearanceJson(String json) =>
      _prefs.setString(_kAppearance, json);
  Future<void> clearAppearance() => _prefs.remove(_kAppearance);

  /// 用户保存的主题预设列表 JSON（ThemePackage 数组）。
  String? get themePresetsJson => _prefs.getString(_kThemePresets);
  Future<void> saveThemePresetsJson(String json) =>
      _prefs.setString(_kThemePresets, json);

  Future<List<String>> toggleFavorite(String word) async {
    final list = favorites;
    if (list.contains(word)) {
      list.remove(word);
    } else {
      list.insert(0, word);
    }
    await _writeList(_kFavorites, list);
    return list;
  }

  Future<List<String>> addHistory(String word) async {
    final list = history
      ..remove(word)
      ..insert(0, word);
    final trimmed = list.take(100).toList();
    await _writeList(_kHistory, trimmed);
    return trimmed;
  }

  Future<List<String>> removeHistory(String word) async {
    final list = history..remove(word);
    await _writeList(_kHistory, list);
    return list;
  }

  Future<void> clearHistory() => _prefs.remove(_kHistory);

  /// 批量并入生词本（导入用）：去重，已有词保留原位置，
  /// 新词按导入顺序追加。返回实际新增数量。
  Future<int> mergeFavorites(List<String> words) async {
    final list = favorites;
    final seen = list.toSet();
    var added = 0;
    for (final w in words) {
      if (seen.add(w)) {
        list.add(w);
        added++;
      }
    }
    await _writeList(_kFavorites, list);
    return added;
  }

  /// 备份恢复：覆盖生词本/历史/设置（不含 API Key）。
  Future<void> restoreBackup({
    required List<String> favorites,
    required List<String> history,
    required bool preferUk,
    required int glassQuality,
  }) async {
    await _writeList(_kFavorites, favorites);
    await _writeList(_kHistory, history.take(100).toList());
    await setPreferUk(preferUk);
    await setGlassQuality(glassQuality);
  }

  // ---- 快捷提示词 ----

  static const _kPrompts = 'prompt_templates';

  /// 全部提示词（内置 + 自定义），按 sortOrder 排序。
  /// 首次使用返回内置 8 类；用户修改后以持久化版本为准。
  List<PromptTemplate> get prompts {
    final raw = _prefs.getString(_kPrompts);
    if (raw == null) return [...BuiltInPrompts.all];
    try {
      final list = (jsonDecode(raw) as List)
          .map((e) => PromptTemplate.fromJson(e as Map<String, dynamic>))
          .toList();
      list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return list;
    } catch (_) {
      return [...BuiltInPrompts.all];
    }
  }

  Future<void> savePrompts(List<PromptTemplate> prompts) async {
    final sorted = [...prompts]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    await _prefs.setString(
      _kPrompts,
      jsonEncode([for (final p in sorted) p.toJson()]),
    );
  }

  // ---- AI 配置（不含 Key；Key 在安全存储） ----

  static const _kAiConfigs = 'ai_configs';
  static const _kDefaultAiConfigId = 'ai_default_config_id';

  List<AiConfig> get aiConfigs {
    final raw = _prefs.getString(_kAiConfigs);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => AiConfig.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAiConfigs(List<AiConfig> configs) => _prefs.setString(
    _kAiConfigs,
    jsonEncode([for (final c in configs) c.toJson()]),
  );

  String? get defaultAiConfigId => _prefs.getString(_kDefaultAiConfigId);

  Future<void> setDefaultAiConfigId(String? id) async {
    if (id == null) {
      await _prefs.remove(_kDefaultAiConfigId);
    } else {
      await _prefs.setString(_kDefaultAiConfigId, id);
    }
  }

  // ---- AI 会话历史 ----

  static const _kConversations = 'ai_conversations';

  List<Conversation> get conversations {
    final raw = _prefs.getString(_kConversations);
    if (raw == null) return [];
    try {
      final list = (jsonDecode(raw) as List)
          .map((e) => Conversation.fromJson(e as Map<String, dynamic>))
          .toList();
      list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveConversations(List<Conversation> conversations) async {
    // 只保留最近 50 个会话，避免无限增长。
    final sorted = [...conversations]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    await _prefs.setString(
      _kConversations,
      jsonEncode([for (final c in sorted.take(50)) c.toJson()]),
    );
  }
}
