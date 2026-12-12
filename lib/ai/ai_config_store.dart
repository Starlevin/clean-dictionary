import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// API Key 安全存储：Android Keystore / iOS Keychain 加密保存，
/// 不进 shared_preferences、不进备份、不写日志。
class AiKeyStore {
  AiKeyStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static String _keyFor(String configId) => 'ai_api_key_$configId';

  Future<String?> read(String configId) =>
      _storage.read(key: _keyFor(configId));

  Future<void> write(String configId, String apiKey) =>
      _storage.write(key: _keyFor(configId), value: apiKey);

  Future<void> delete(String configId) =>
      _storage.delete(key: _keyFor(configId));
}
