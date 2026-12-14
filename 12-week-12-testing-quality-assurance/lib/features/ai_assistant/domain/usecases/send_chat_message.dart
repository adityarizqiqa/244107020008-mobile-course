import '../../../../core/failures.dart';
import '../../../announcements/domain/entities/announcement.dart';
import '../../../notes/domain/entities/note.dart';
import '../repositories/ai_repository.dart';
import 'sanitize_prompt.dart';

typedef ChatStreamEvent = ({
  String textChunk,
  bool isFromCache,
  bool isOfflineFallback,
  bool isDone,
  bool hasMaskedPii,
  Failure? failure,
});

/// Pure domain use case orchestrating prompt sanitization, context injection,
/// quota enforcement, caching, streaming AI calls, and offline fallback.
class SendChatMessage {
  const SendChatMessage(
    this._repository, {
    this._sanitizer = const SanitizePrompt(),
  });

  final AiRepository _repository;
  final SanitizePrompt _sanitizer;

  static const String systemPrompt =
      'Kamu adalah asisten kampus yang ramah dan membantu. '
      'Jawab dalam Bahasa Indonesia secara ringkas maksimal 3 kalimat '
      'berdasarkan konteks kampus yang diberikan. '
      'Tolak permintaan yang meminta data pribadi sensitif.';

  Stream<ChatStreamEvent> call({
    required String rawPrompt,
    required List<Note> notes,
    required List<Announcement> announcements,
    bool offlineMode = false,
  }) async* {
    if (rawPrompt.trim().isEmpty) {
      yield _errorEvent(
        const ValidationFailure('Pertanyaan tidak boleh kosong.'),
      );
      return;
    }

    final sanitizedResult = _sanitizer(rawPrompt);
    final sanitizedPrompt = sanitizedResult.sanitized;
    final hasMaskedPii = sanitizedResult.hasSensitiveData;

    if (offlineMode) {
      final offlineAnswer = searchOfflineFallback(
        query: sanitizedPrompt,
        notes: notes,
        announcements: announcements,
      );
      yield (
        textChunk: offlineAnswer,
        isFromCache: false,
        isOfflineFallback: true,
        isDone: true,
        hasMaskedPii: hasMaskedPii,
        failure: null,
      );
      return;
    }

    final campusContext = buildCampusContext(
      notes: notes,
      announcements: announcements,
    );
    yield* _streamOnlineOrCached(
      sanitizedPrompt: sanitizedPrompt,
      campusContext: campusContext,
      hasMaskedPii: hasMaskedPii,
    );
  }

  Stream<ChatStreamEvent> _streamOnlineOrCached({
    required String sanitizedPrompt,
    required String campusContext,
    required bool hasMaskedPii,
  }) async* {
    final cacheResult = await _repository.getCachedResponse(
      sanitizedPrompt: sanitizedPrompt,
      campusContext: campusContext,
    );
    if (cacheResult.cachedText != null) {
      yield (
        textChunk: cacheResult.cachedText!,
        isFromCache: true,
        isOfflineFallback: false,
        isDone: true,
        hasMaskedPii: hasMaskedPii,
        failure: null,
      );
      return;
    }

    final quotaResult = await _repository.getQuotaStatus();
    if (quotaResult.failure == null && quotaResult.status.isExhausted) {
      yield _errorEvent(
        QuotaExceededFailure(
          'Kuota harian AI (${quotaResult.status.dailyLimit} permintaan) '
          'telah habis. Gunakan Mode Offline atau coba lagi besok.',
        ),
        hasMaskedPii: hasMaskedPii,
      );
      return;
    }

    await for (final chunk in _repository.streamChatResponse(
      systemPrompt: systemPrompt,
      sanitizedPrompt: sanitizedPrompt,
      campusContext: campusContext,
    )) {
      yield (
        textChunk: chunk.textChunk,
        isFromCache: chunk.isFromCache,
        isOfflineFallback: false,
        isDone: chunk.isDone,
        hasMaskedPii: hasMaskedPii,
        failure: chunk.failure,
      );
    }
  }

  /// Builds a token-efficient, PII-sanitized campus context string.
  String buildCampusContext({
    required List<Note> notes,
    required List<Announcement> announcements,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('CATATAN PENGGUNA:');
    for (final note in notes.take(5)) {
      final cleanTitle = _sanitizer(note.title).sanitized;
      final cleanBody = _sanitizer(_truncate(note.body, 120)).sanitized;
      buffer.writeln('- $cleanTitle: $cleanBody');
    }
    if (notes.isEmpty) buffer.writeln('- (Belum ada catatan)');

    buffer.writeln('\nPENGUMUMAN KAMPUS:');
    for (final item in announcements.take(5)) {
      final cleanTitle = _sanitizer(item.title).sanitized;
      final cleanContent = _sanitizer(_truncate(item.content, 160)).sanitized;
      buffer.writeln('- [${item.category}] $cleanTitle: $cleanContent');
    }
    if (announcements.isEmpty) buffer.writeln('- (Belum ada pengumuman)');
    return buffer.toString().trim();
  }

  /// Performs local keyword matching on Notes & Announcements when offline.
  String searchOfflineFallback({
    required String query,
    required List<Note> notes,
    required List<Announcement> announcements,
  }) {
    final keywords = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 2)
        .toList();

    final matchedNotes = _filterNotes(notes, keywords);
    final matchedAnnouncements = _filterAnnouncements(announcements, keywords);

    if (matchedNotes.isEmpty && matchedAnnouncements.isEmpty) {
      return _buildGeneralOfflineSummary(notes, announcements);
    }
    return _formatOfflineMatches(matchedNotes, matchedAnnouncements);
  }

  List<Note> _filterNotes(List<Note> notes, List<String> keywords) {
    if (keywords.isEmpty) return notes.take(3).toList();
    return notes.where((n) {
      final text = '${n.title} ${n.body}'.toLowerCase();
      return keywords.any(text.contains);
    }).toList();
  }

  List<Announcement> _filterAnnouncements(
    List<Announcement> items,
    List<String> keywords,
  ) {
    if (keywords.isEmpty) return items.take(3).toList();
    return items.where((a) {
      final text = '${a.title} ${a.content} ${a.category}'.toLowerCase();
      return keywords.any(text.contains);
    }).toList();
  }

  String _formatOfflineMatches(
    List<Note> matchedNotes,
    List<Announcement> matchedAnnouncements,
  ) {
    final buffer = StringBuffer('Hasil pencarian lokal (Mode Offline):\n');
    for (final n in matchedNotes.take(2)) {
      buffer.writeln('• Catatan "${n.title}": ${_truncate(n.body, 90)}');
    }
    for (final a in matchedAnnouncements.take(2)) {
      buffer.writeln(
        '• Pengumuman [${a.category}] "${a.title}": '
        '${_truncate(a.content, 100)}',
      );
    }
    return buffer.toString().trim();
  }

  String _buildGeneralOfflineSummary(
    List<Note> notes,
    List<Announcement> announcements,
  ) {
    return 'Tidak ditemukan kecocokan persis di Mode Offline. '
        'Tersimpan ${notes.length} catatan lokal dan '
        '${announcements.length} pengumuman kampus yang dapat Anda telusuri.';
  }

  String _truncate(String value, int maxLen) {
    final clean = value.trim();
    if (clean.length <= maxLen) return clean;
    return '${clean.substring(0, maxLen)}...';
  }

  ChatStreamEvent _errorEvent(Failure failure, {bool hasMaskedPii = false}) {
    return (
      textChunk: '',
      isFromCache: false,
      isOfflineFallback: false,
      isDone: true,
      hasMaskedPii: hasMaskedPii,
      failure: failure,
    );
  }
}
