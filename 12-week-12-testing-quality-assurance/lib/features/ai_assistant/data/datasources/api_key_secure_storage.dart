import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class ApiKeyStore {
  Future<String?> readApiKey();
  Future<void> saveApiKey(String apiKey);
  Future<void> deleteApiKey();
}

class ApiKeySecureStorage implements ApiKeyStore {
  ApiKeySecureStorage({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(
              resetOnError: true,
              migrateWithBackup: false,
              keyCipherAlgorithm:
                  KeyCipherAlgorithm.RSA_ECB_OAEPwithSHA_256andMGF1Padding,
              storageCipherAlgorithm: StorageCipherAlgorithm.AES_GCM_NoPadding,
            ),
          );

  final FlutterSecureStorage _storage;

  static const String apiKeyStorageKey = 'gemini_api_key';

  @override
  Future<String?> readApiKey() {
    return _storage.read(key: apiKeyStorageKey);
  }

  @override
  Future<void> saveApiKey(String apiKey) {
    return _storage.write(key: apiKeyStorageKey, value: apiKey.trim());
  }

  @override
  Future<void> deleteApiKey() {
    return _storage.delete(key: apiKeyStorageKey);
  }
}
