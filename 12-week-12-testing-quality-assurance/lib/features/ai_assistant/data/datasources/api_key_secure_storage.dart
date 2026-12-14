import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure storage datasource for persisting the Gemini API key.
class ApiKeySecureStorage {
  ApiKeySecureStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const String apiKeyStorageKey = 'gemini_api_key';

  Future<String?> readApiKey() {
    return _storage.read(key: apiKeyStorageKey);
  }

  Future<void> saveApiKey(String apiKey) {
    return _storage.write(key: apiKeyStorageKey, value: apiKey.trim());
  }

  Future<void> deleteApiKey() {
    return _storage.delete(key: apiKeyStorageKey);
  }
}
