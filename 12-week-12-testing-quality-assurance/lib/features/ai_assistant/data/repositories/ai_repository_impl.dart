import '../../../../core/failures.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/ai_repository.dart';
import '../datasources/ai_local_cache_datasource.dart';
import '../datasources/api_key_secure_storage.dart';
import '../datasources/gemini_remote_datasource.dart';

/// Concrete implementation of [AiRepository] combining secure storage,
/// SQLite response caching, daily quota tracking, and Gemini SSE streaming.
class AiRepositoryImpl implements AiRepository {
  AiRepositoryImpl({
    required this._secureStorage,
    required this._cacheDataSource,
    required this._remoteDataSource,
  });

  final ApiKeySecureStorage _secureStorage;
  final AiLocalCacheDataSource _cacheDataSource;
  final GeminiRemoteDataSource _remoteDataSource;

  @override
  Future<({String? cachedText, Failure? failure})> getCachedResponse({
    required String sanitizedPrompt,
    required String campusContext,
  }) async {
    try {
      final hash = _cacheDataSource.computePromptHash(
        prompt: sanitizedPrompt,
        campusContext: campusContext,
      );
      final cached = await _cacheDataSource.getCachedResponse(hash);
      return (cachedText: cached, failure: null);
    } catch (e) {
      return (
        cachedText: null,
        failure: LocalFailure('Gagal membaca cache lokal: $e'),
      );
    }
  }

  @override
  Stream<AiStreamResult> streamChatResponse({
    required String systemPrompt,
    required String sanitizedPrompt,
    required String campusContext,
  }) async* {
    final hash = _cacheDataSource.computePromptHash(
      prompt: sanitizedPrompt,
      campusContext: campusContext,
    );
    final cached = await _safeReadCache(hash);
    if (cached != null) {
      yield (textChunk: cached, isFromCache: true, isDone: true, failure: null);
      return;
    }

    final apiKey = (await _secureStorage.readApiKey())?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      yield _errorChunk(
        const UnauthorizedFailure(
          'API Key Gemini belum diatur. Buka Pengaturan untuk memasukkan kunci.',
        ),
      );
      return;
    }

    final used = await _safeReadQuota();
    if (used >= AiRepository.maxDailyQuota) {
      yield _errorChunk(
        const QuotaExceededFailure(
          'Kuota harian AI (20 permintaan/hari) telah tercapai.',
        ),
      );
      return;
    }

    yield* _streamAndCache(
      hash: hash,
      apiKey: apiKey,
      systemPrompt: systemPrompt,
      sanitizedPrompt: sanitizedPrompt,
      campusContext: campusContext,
    );
  }

  Stream<AiStreamResult> _streamAndCache({
    required String hash,
    required String apiKey,
    required String systemPrompt,
    required String sanitizedPrompt,
    required String campusContext,
  }) async* {
    final buffer = StringBuffer();
    Failure? streamFailure;

    await for (final chunk in _remoteDataSource.streamGenerateContent(
      apiKey: apiKey,
      systemPrompt: systemPrompt,
      sanitizedPrompt: sanitizedPrompt,
      campusContext: campusContext,
    )) {
      if (chunk.failure != null) {
        streamFailure = chunk.failure;
        break;
      }
      buffer.write(chunk.textChunk);
      yield (
        textChunk: chunk.textChunk,
        isFromCache: false,
        isDone: false,
        failure: null,
      );
    }

    if (streamFailure != null) {
      yield _errorChunk(streamFailure);
      return;
    }

    final fullText = buffer.toString().trim();
    if (fullText.isEmpty) {
      yield _errorChunk(
        const NetworkFailure('AI tidak mengembalikan teks jawaban.'),
      );
      return;
    }

    await _cacheDataSource.saveCachedResponse(hash, fullText);
    await _cacheDataSource.incrementQuotaToday();
    yield (textChunk: '', isFromCache: false, isDone: true, failure: null);
  }

  @override
  Future<({String? apiKey, Failure? failure})> getApiKey() async {
    try {
      final key = await _secureStorage.readApiKey();
      return (apiKey: key, failure: null);
    } catch (e) {
      return (
        apiKey: null,
        failure: LocalFailure('Gagal membaca API Key aman: $e'),
      );
    }
  }

  @override
  Future<({bool success, Failure? failure})> saveApiKey(String apiKey) async {
    try {
      await _secureStorage.saveApiKey(apiKey);
      return (success: true, failure: null);
    } catch (e) {
      return (
        success: false,
        failure: LocalFailure('Gagal menyimpan API Key aman: $e'),
      );
    }
  }

  @override
  Future<({bool success, Failure? failure})> deleteApiKey() async {
    try {
      await _secureStorage.deleteApiKey();
      return (success: true, failure: null);
    } catch (e) {
      return (
        success: false,
        failure: LocalFailure('Gagal menghapus API Key: $e'),
      );
    }
  }

  @override
  Future<({AiQuotaStatus status, Failure? failure})> getQuotaStatus() async {
    try {
      final used = await _cacheDataSource.getQuotaUsedToday();
      return (
        status: AiQuotaStatus(
          usedToday: used,
          dailyLimit: AiRepository.maxDailyQuota,
        ),
        failure: null,
      );
    } catch (e) {
      return (
        status: const AiQuotaStatus(
          usedToday: 0,
          dailyLimit: AiRepository.maxDailyQuota,
        ),
        failure: LocalFailure('Gagal membaca status kuota harian: $e'),
      );
    }
  }

  Future<String?> _safeReadCache(String hash) async {
    try {
      return await _cacheDataSource.getCachedResponse(hash);
    } catch (_) {
      return null;
    }
  }

  Future<int> _safeReadQuota() async {
    try {
      return await _cacheDataSource.getQuotaUsedToday();
    } catch (_) {
      return 0;
    }
  }

  AiStreamResult _errorChunk(Failure failure) {
    return (textChunk: '', isFromCache: false, isDone: true, failure: failure);
  }
}
