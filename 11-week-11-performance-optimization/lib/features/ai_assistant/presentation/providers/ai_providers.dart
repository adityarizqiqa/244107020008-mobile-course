import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/failures.dart';
import '../../../announcements/domain/entities/announcement.dart';
import '../../../announcements/presentation/providers/announcement_providers.dart';
import '../../../notes/domain/entities/note.dart';
import '../../../notes/presentation/providers/notes_providers.dart';
import '../../data/datasources/ai_local_cache_datasource.dart';
import '../../data/datasources/api_key_secure_storage.dart';
import '../../data/datasources/gemini_remote_datasource.dart';
import '../../data/repositories/ai_repository_impl.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/ai_repository.dart';
import '../../domain/usecases/manage_api_key.dart';
import '../../domain/usecases/sanitize_prompt.dart';
import '../../domain/usecases/send_chat_message.dart';

// ---------------------------------------------------------
// DATA LAYER DI
// ---------------------------------------------------------
final apiKeyStorageProvider = Provider<ApiKeySecureStorage>((ref) {
  return ApiKeySecureStorage();
});

final aiCacheDataSourceProvider = Provider<AiLocalCacheDataSource>((ref) {
  return AiLocalCacheDataSource();
});

final geminiRemoteDataSourceProvider = Provider<GeminiRemoteDataSource>((ref) {
  return GeminiRemoteDataSource();
});

final aiRepositoryProvider = Provider<AiRepository>((ref) {
  return AiRepositoryImpl(
    secureStorage: ref.watch(apiKeyStorageProvider),
    cacheDataSource: ref.watch(aiCacheDataSourceProvider),
    remoteDataSource: ref.watch(geminiRemoteDataSourceProvider),
  );
});

// ---------------------------------------------------------
// DOMAIN LAYER DI
// ---------------------------------------------------------
final sanitizePromptProvider = Provider<SanitizePrompt>((ref) {
  return const SanitizePrompt();
});

final manageApiKeyUseCaseProvider = Provider<ManageApiKey>((ref) {
  return ManageApiKey(ref.watch(aiRepositoryProvider));
});

final sendChatMessageUseCaseProvider = Provider<SendChatMessage>((ref) {
  return SendChatMessage(
    ref.watch(aiRepositoryProvider),
    sanitizer: ref.watch(sanitizePromptProvider),
  );
});

// ---------------------------------------------------------
// PRESENTATION STATE (Riverpod 3.x Notifier & AsyncNotifier)
// ---------------------------------------------------------
class ApiKeyNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    final result = await ref.watch(manageApiKeyUseCaseProvider).getApiKey();
    return result.apiKey;
  }

  Future<Failure?> saveKey(String rawKey) async {
    final result = await ref
        .read(manageApiKeyUseCaseProvider)
        .saveApiKey(rawKey);
    if (result.failure != null) return result.failure;
    ref.invalidateSelf();
    await future;
    return null;
  }

  Future<Failure?> deleteKey() async {
    final result = await ref.read(manageApiKeyUseCaseProvider).deleteApiKey();
    if (result.failure != null) return result.failure;
    ref.invalidateSelf();
    await future;
    return null;
  }
}

final apiKeyProvider = AsyncNotifierProvider<ApiKeyNotifier, String?>(
  ApiKeyNotifier.new,
);

class AiQuotaNotifier extends AsyncNotifier<AiQuotaStatus> {
  @override
  Future<AiQuotaStatus> build() async {
    final result = await ref.watch(aiRepositoryProvider).getQuotaStatus();
    return result.status;
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
  }
}

final aiQuotaProvider = AsyncNotifierProvider<AiQuotaNotifier, AiQuotaStatus>(
  AiQuotaNotifier.new,
);

class AiChatState {
  const AiChatState({
    this.messages = const [],
    this.isStreaming = false,
    this.activeError,
    this.lastPrompt,
    this.isOfflineMode = false,
  });

  final List<ChatMessage> messages;
  final bool isStreaming;
  final Failure? activeError;
  final String? lastPrompt;
  final bool isOfflineMode;

  AiChatState copyWith({
    List<ChatMessage>? messages,
    bool? isStreaming,
    Failure? activeError,
    bool clearError = false,
    String? lastPrompt,
    bool? isOfflineMode,
  }) {
    return AiChatState(
      messages: messages ?? this.messages,
      isStreaming: isStreaming ?? this.isStreaming,
      activeError: clearError ? null : (activeError ?? this.activeError),
      lastPrompt: lastPrompt ?? this.lastPrompt,
      isOfflineMode: isOfflineMode ?? this.isOfflineMode,
    );
  }
}

class AiChatNotifier extends Notifier<AiChatState> {
  @override
  AiChatState build() => const AiChatState();

  Future<void> sendMessage(String rawPrompt, {bool isRetry = false}) async {
    if (state.isStreaming) return;
    final trimmed = rawPrompt.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(
        activeError: const ValidationFailure('Pertanyaan tidak boleh kosong.'),
      );
      return;
    }

    final sanitized = ref.read(sanitizePromptProvider)(trimmed);
    final assistantId = _startConversationTurn(
      displayPrompt: sanitized.sanitized,
      rawPrompt: trimmed,
      hasMaskedPii: sanitized.hasSensitiveData,
      isRetry: isRetry,
    );

    final notes = await _safeLoadNotes();
    final announcements = await _safeLoadAnnouncements();

    await _consumeChatStream(
      assistantId: assistantId,
      rawPrompt: trimmed,
      notes: notes,
      announcements: announcements,
    );
  }

  String _startConversationTurn({
    required String displayPrompt,
    required String rawPrompt,
    required bool hasMaskedPii,
    required bool isRetry,
  }) {
    final now = DateTime.now();
    final assistantId = 'a-${now.microsecondsSinceEpoch + 1}';
    final placeholder = ChatMessage(
      id: assistantId,
      role: ChatRole.assistant,
      text: '',
      timestamp: now,
      isStreaming: true,
    );

    final alreadyHasUserPrompt =
        isRetry &&
        state.messages.isNotEmpty &&
        state.messages.last.role == ChatRole.user &&
        state.messages.last.text == displayPrompt;

    final nextMessages = alreadyHasUserPrompt
        ? [...state.messages, placeholder]
        : [
            ...state.messages,
            ChatMessage(
              id: 'u-${now.microsecondsSinceEpoch}',
              role: ChatRole.user,
              text: displayPrompt,
              timestamp: now,
              hasMaskedPii: hasMaskedPii,
            ),
            placeholder,
          ];

    state = state.copyWith(
      messages: nextMessages,
      isStreaming: true,
      clearError: true,
      lastPrompt: rawPrompt,
    );
    return assistantId;
  }

  Future<void> _consumeChatStream({
    required String assistantId,
    required String rawPrompt,
    required List<Note> notes,
    required List<Announcement> announcements,
  }) async {
    final useCase = ref.read(sendChatMessageUseCaseProvider);
    final buffer = StringBuffer();

    await for (final event in useCase(
      rawPrompt: rawPrompt,
      notes: notes,
      announcements: announcements,
      offlineMode: state.isOfflineMode,
    )) {
      if (event.failure != null) {
        _handleStreamError(assistantId, event.failure!);
        return;
      }
      buffer.write(event.textChunk);
      _updateAssistantMessage(
        assistantId: assistantId,
        text: buffer.toString(),
        isStreaming: !event.isDone,
        isFromCache: event.isFromCache,
        isOfflineFallback: event.isOfflineFallback,
      );
    }

    state = state.copyWith(isStreaming: false);
    ref.invalidate(aiQuotaProvider);
  }

  void _updateAssistantMessage({
    required String assistantId,
    required String text,
    required bool isStreaming,
    required bool isFromCache,
    required bool isOfflineFallback,
  }) {
    final updated = [
      for (final msg in state.messages)
        if (msg.id == assistantId)
          msg.copyWith(
            text: text,
            isStreaming: isStreaming,
            isFromCache: isFromCache,
            isOfflineFallback: isOfflineFallback,
          )
        else
          msg,
    ];
    state = state.copyWith(messages: updated, isStreaming: isStreaming);
  }

  void _handleStreamError(String assistantId, Failure failure) {
    final cleaned = state.messages
        .where((m) => !(m.id == assistantId && m.text.isEmpty))
        .map((m) => m.id == assistantId ? m.copyWith(isStreaming: false) : m)
        .toList();
    state = state.copyWith(
      messages: cleaned,
      isStreaming: false,
      activeError: failure,
    );
  }

  Future<void> retryLastMessage() async {
    final prompt = state.lastPrompt;
    if (prompt == null || state.isStreaming) return;
    state = state.copyWith(clearError: true);
    await sendMessage(prompt, isRetry: true);
  }

  Future<void> activateOfflineFallback() async {
    state = state.copyWith(isOfflineMode: true, clearError: true);
    final prompt = state.lastPrompt;
    if (prompt != null && !state.isStreaming) {
      await sendMessage(prompt, isRetry: true);
    }
  }

  void setOfflineMode(bool enabled) {
    state = state.copyWith(isOfflineMode: enabled, clearError: true);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  void clearChat() {
    state = AiChatState(isOfflineMode: state.isOfflineMode);
  }

  Future<List<Note>> _safeLoadNotes() async {
    try {
      return await ref.read(notesProvider.future);
    } catch (_) {
      return const <Note>[];
    }
  }

  Future<List<Announcement>> _safeLoadAnnouncements() async {
    try {
      return await ref.read(announcementsProvider.future);
    } catch (_) {
      return const <Announcement>[];
    }
  }
}

final aiChatProvider = NotifierProvider<AiChatNotifier, AiChatState>(
  AiChatNotifier.new,
);
