import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/features/ai_assistant/domain/entities/chat_message.dart';
import 'package:clean_architecture/features/ai_assistant/domain/repositories/ai_repository.dart';

/// Controllable in-memory fake for [AiRepository].
class FakeAiRepository implements AiRepository {
  FakeAiRepository({
    this.cachedAnswer,
    this.usedToday = 0,
    this.dailyLimit = 20,
    this.apiKey = 'test-key',
    this.streamChunks = const ['Halo, ', 'ini jawaban AI.'],
    this.streamFailure,
    this.error,
  });

  String? cachedAnswer;
  int usedToday;
  int dailyLimit;
  String? apiKey;
  List<String> streamChunks;
  Failure? streamFailure;
  Exception? error;
  String? lastReceivedPrompt;
  String? lastReceivedContext;
  bool streamCalled = false;

  @override
  Future<({String? cachedText, Failure? failure})> getCachedResponse({
    required String sanitizedPrompt,
    required String campusContext,
  }) async {
    if (error != null) {
      throw error!;
    }
    return (cachedText: cachedAnswer, failure: null);
  }

  @override
  Stream<AiStreamResult> streamChatResponse({
    required String systemPrompt,
    required String sanitizedPrompt,
    required String campusContext,
  }) async* {
    streamCalled = true;
    lastReceivedPrompt = sanitizedPrompt;
    lastReceivedContext = campusContext;

    if (error != null) {
      throw error!;
    }
    if (streamFailure != null) {
      yield (
        textChunk: '',
        isFromCache: false,
        isDone: true,
        failure: streamFailure,
      );
      return;
    }

    for (var i = 0; i < streamChunks.length; i++) {
      yield (
        textChunk: streamChunks[i],
        isFromCache: false,
        isDone: i == streamChunks.length - 1,
        failure: null,
      );
    }
  }

  @override
  Future<({String? apiKey, Failure? failure})> getApiKey() async {
    if (error != null) {
      throw error!;
    }
    return (apiKey: apiKey, failure: null);
  }

  @override
  Future<({bool success, Failure? failure})> saveApiKey(String key) async {
    if (error != null) {
      throw error!;
    }
    apiKey = key;
    return (success: true, failure: null);
  }

  @override
  Future<({bool success, Failure? failure})> deleteApiKey() async {
    if (error != null) {
      throw error!;
    }
    apiKey = null;
    return (success: true, failure: null);
  }

  @override
  Future<({AiQuotaStatus status, Failure? failure})> getQuotaStatus() async {
    if (error != null) {
      throw error!;
    }
    return (
      status: AiQuotaStatus(usedToday: usedToday, dailyLimit: dailyLimit),
      failure: null,
    );
  }
}
