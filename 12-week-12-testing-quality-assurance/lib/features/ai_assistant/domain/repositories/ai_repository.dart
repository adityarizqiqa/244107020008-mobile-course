import '../../../../core/failures.dart';
import '../entities/chat_message.dart';

/// Stream chunk returned from AI assistant repository.
typedef AiStreamResult = ({
  String textChunk,
  bool isFromCache,
  bool isDone,
  Failure? failure,
});

/// Pure domain contract for AI chat, API key management, caching, and quota.
abstract interface class AiRepository {
  static const int maxDailyQuota = 20;

  /// Checks if a response for [sanitizedPrompt] + [campusContext] is cached.
  Future<({String? cachedText, Failure? failure})> getCachedResponse({
    required String sanitizedPrompt,
    required String campusContext,
  });

  /// Streams AI answer chunks from Gemini API (or cache).
  Stream<AiStreamResult> streamChatResponse({
    required String systemPrompt,
    required String sanitizedPrompt,
    required String campusContext,
  });

  Future<({String? apiKey, Failure? failure})> getApiKey();
  Future<({bool success, Failure? failure})> saveApiKey(String apiKey);
  Future<({bool success, Failure? failure})> deleteApiKey();
  Future<({AiQuotaStatus status, Failure? failure})> getQuotaStatus();
}
