import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 本地持久化：生词本、查词历史、设置。用 shared_preferences 存 JSON。
class Storage {
  Storage(this._prefs);

  final SharedPreferences _prefs;

  /// 旧版本（AI 阶段）遗留的存储键：基础验收版无 AI，
  /// 启动时直接清理，不迁移、不保留可见入口。
  static const _legacyAiKeys = [
    'prompt_templates',
    'ai_configs',
    'ai_default_config_id',
    'ai_conversations',
    'ai_byok_base_url',
    'ai_byok_model',
  ];

  static Future<Storage> open() async {
    final prefs = await SharedPreferences.getInstance();
    var hadLegacyAi = false;
    for (final key in _legacyAiKeys) {
      if (prefs.containsKey(key)) {
        hadLegacyAi = true;
        await prefs.remove(key);
      }
    }
    // 旧 BYOK 加密 Key（原生 Keystore 密文）一并清除；无旧配置不触通道。
    if (!hadLegacyAi) return Storage(prefs);
    try {
      await const MethodChannel('lexisle/platform')
          .invokeMethod<bool>('secretDelete', {'key': 'ai_byok_api_key'})
          .timeout(const Duration(milliseconds: 500));
    } catch (_) {}
    return Storage(prefs);
  }

  static const _kFavorites = 'favorites';
  static const _kHistory = 'history';
  static const _kPreferUk = 'prefer_uk';
  static const _kGlassQuality = 'glass_quality';
  static const _kGreetingEnabled = 'greeting_enabled';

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

  /// 首页本地问候开关，默认开。问候纯本地生成，不联网。
  bool get greetingEnabled => _prefs.getBool(_kGreetingEnabled) ?? true;
  Future<void> setGreetingEnabled(bool value) =>
      _prefs.setBool(_kGreetingEnabled, value);

  /// 液态玻璃档位：0 关闭 / 1 标准 / 2 极致，默认标准。
  /// 第四阶段起外观配置是事实来源，这里保留作旧版本迁移与备份兼容。
  bool get hasGlassQuality => _prefs.containsKey(_kGlassQuality);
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
}
