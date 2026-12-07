/// Role of a participant in the AI Campus Assistant conversation.
enum ChatRole { user, assistant }

/// Pure domain entity representing a single chat message.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
    this.isFromCache = false,
    this.isOfflineFallback = false,
    this.isStreaming = false,
    this.hasMaskedPii = false,
  });

  final String id;
  final ChatRole role;
  final String text;
  final DateTime timestamp;
  final bool isFromCache;
  final bool isOfflineFallback;
  final bool isStreaming;
  final bool hasMaskedPii;

  ChatMessage copyWith({
    String? id,
    ChatRole? role,
    String? text,
    DateTime? timestamp,
    bool? isFromCache,
    bool? isOfflineFallback,
    bool? isStreaming,
    bool? hasMaskedPii,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      isFromCache: isFromCache ?? this.isFromCache,
      isOfflineFallback: isOfflineFallback ?? this.isOfflineFallback,
      isStreaming: isStreaming ?? this.isStreaming,
      hasMaskedPii: hasMaskedPii ?? this.hasMaskedPii,
    );
  }
}

/// Pure domain value object representing daily AI request quota status.
class AiQuotaStatus {
  const AiQuotaStatus({required this.usedToday, required this.dailyLimit});

  final int usedToday;
  final int dailyLimit;

  int get remaining => (dailyLimit - usedToday).clamp(0, dailyLimit);
  bool get isExhausted => usedToday >= dailyLimit;
}
