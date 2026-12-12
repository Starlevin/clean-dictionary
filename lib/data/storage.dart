import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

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
  int get glassQuality => _prefs.getInt(_kGlassQuality) ?? 1;
  Future<void> setGlassQuality(int value) =>
      _prefs.setInt(_kGlassQuality, value);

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
}
