import '../../../../core/failures.dart';
import '../repositories/ai_repository.dart';

/// Pure domain use case for validating, reading, saving, and deleting API key.
class ManageApiKey {
  const ManageApiKey(this._repository);

  final AiRepository _repository;

  Future<({String? apiKey, Failure? failure})> getApiKey() {
    return _repository.getApiKey();
  }

  Future<({bool success, Failure? failure})> saveApiKey(String rawKey) {
    var trimmed = rawKey.trim();
    if ((trimmed.startsWith('"') && trimmed.endsWith('"')) ||
        (trimmed.startsWith("'") && trimmed.endsWith("'"))) {
      trimmed = trimmed.substring(1, trimmed.length - 1).trim();
    }
    if (trimmed.isEmpty) {
      return Future.value((
        success: false,
        failure: const ValidationFailure('API Key Gemini tidak boleh kosong.'),
      ));
    }
    return _repository.saveApiKey(trimmed);
  }

  Future<({bool success, Failure? failure})> deleteApiKey() {
    return _repository.deleteApiKey();
  }
}
