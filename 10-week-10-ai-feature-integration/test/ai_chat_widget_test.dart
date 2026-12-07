import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/features/ai_assistant/domain/entities/chat_message.dart';
import 'package:clean_architecture/features/ai_assistant/domain/repositories/ai_repository.dart';
import 'package:clean_architecture/features/ai_assistant/presentation/pages/ai_chat_page.dart';
import 'package:clean_architecture/features/ai_assistant/presentation/providers/ai_providers.dart';
import 'package:clean_architecture/features/announcements/domain/entities/announcement.dart';
import 'package:clean_architecture/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:clean_architecture/features/notes/domain/entities/note.dart';
import 'package:clean_architecture/features/notes/presentation/providers/notes_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class WidgetFakeAiRepository implements AiRepository {
  WidgetFakeAiRepository({
    this.cachedAnswer,
    this.streamFailure,
    this.initialKey,
  });

  String? cachedAnswer;
  Failure? streamFailure;
  String? initialKey;

  @override
  Future<({String? cachedText, Failure? failure})> getCachedResponse({
    required String sanitizedPrompt,
    required String campusContext,
  }) async {
    return (cachedText: cachedAnswer, failure: null);
  }

  @override
  Stream<AiStreamResult> streamChatResponse({
    required String systemPrompt,
    required String sanitizedPrompt,
    required String campusContext,
  }) async* {
    if (streamFailure != null) {
      yield (
        textChunk: '',
        isFromCache: false,
        isDone: true,
        failure: streamFailure,
      );
      return;
    }
    yield (
      textChunk: 'UTS dimulai 19 Oktober sesuai pengumuman.',
      isFromCache: false,
      isDone: true,
      failure: null,
    );
  }

  @override
  Future<({String? apiKey, Failure? failure})> getApiKey() async {
    return (apiKey: initialKey, failure: null);
  }

  @override
  Future<({bool success, Failure? failure})> saveApiKey(String apiKey) async {
    initialKey = apiKey;
    return (success: true, failure: null);
  }

  @override
  Future<({bool success, Failure? failure})> deleteApiKey() async {
    initialKey = null;
    return (success: true, failure: null);
  }

  @override
  Future<({AiQuotaStatus status, Failure? failure})> getQuotaStatus() async {
    return (
      status: const AiQuotaStatus(usedToday: 2, dailyLimit: 20),
      failure: null,
    );
  }
}

Widget _buildTestApp(WidgetFakeAiRepository repo) {
  final notes = [
    Note(
      id: 1,
      title: 'Rangkuman UTS',
      body: 'Materi Riverpod dan Clean Architecture.',
      updatedAt: DateTime(2026, 12, 1),
    ),
  ];
  final announcements = [
    Announcement(
      id: 1,
      title: 'Jadwal UTS Ganjil',
      content: 'Pelaksanaan ujian luring tanggal 19 Oktober.',
      publishedAt: DateTime(2026, 12, 1),
    ),
  ];

  return ProviderScope(
    overrides: [
      aiRepositoryProvider.overrideWithValue(repo),
      notesProvider.overrideWith((ref) async => notes),
      announcementsProvider.overrideWith((ref) async => announcements),
    ],
    child: const MaterialApp(home: AiChatPage()),
  );
}

void main() {
  testWidgets(
    'Menampilkan halaman chat, simpan API Key via dialog, dan badge cache',
    (tester) async {
      final repo = WidgetFakeAiRepository(
        cachedAnswer: 'Jawaban cepat dari SQLite cache.',
      );

      await tester.pumpWidget(_buildTestApp(repo));
      await tester.pumpAndSettle();

      expect(find.text('Asisten Kampus AI'), findsOneWidget);
      expect(find.text('Kuota: 18/20'), findsOneWidget);

      // Buka dialog pengaturan API Key dan simpan kunci
      await tester.tap(find.byKey(const Key('ai_settings_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('gemini_api_key_field')),
        'AIzaDemoKey999',
      );
      await tester.tap(find.byKey(const Key('save_api_key_button')));
      await tester.pumpAndSettle();

      expect(repo.initialKey, 'AIzaDemoKey999');
      expect(
        find.text('API Key Gemini berhasil disimpan aman.'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Kirim pertanyaan dan verifikasi respons cache tampil
      await tester.enterText(
        find.byKey(const Key('ai_prompt_field')),
        'Kapan UTS?',
      );
      await tester.tap(find.byKey(const Key('send_ai_button')));
      await tester.pumpAndSettle();

      expect(find.text('Jawaban cepat dari SQLite cache.'), findsOneWidget);
      expect(find.text('Dari Cache Lokal'), findsOneWidget);
    },
  );

  testWidgets(
    'Menampilkan error fallback banner dan menjalankan Mode Offline saat offline',
    (tester) async {
      final repo = WidgetFakeAiRepository(
        streamFailure: const OfflineFailure('Tidak ada koneksi internet.'),
      );

      await tester.pumpWidget(_buildTestApp(repo));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ai_prompt_field')),
        'jadwal UTS',
      );
      await tester.tap(find.byKey(const Key('send_ai_button')));
      await tester.pumpAndSettle();

      // Verifikasi error banner muncul lengkap dengan 2 tombol aksi
      expect(find.byKey(const Key('ai_error_banner')), findsOneWidget);
      expect(find.byKey(const Key('retry_ai_button')), findsOneWidget);
      expect(find.byKey(const Key('offline_fallback_button')), findsOneWidget);

      // Tekan "Gunakan Mode Offline" dan verifikasi pencarian lokal jalan
      await tester.tap(find.byKey(const Key('offline_fallback_button')));
      await tester.pumpAndSettle();

      expect(find.text('Mode Offline Lokal'), findsOneWidget);
      expect(find.textContaining('Rangkuman UTS'), findsOneWidget);
      expect(find.textContaining('Jadwal UTS Ganjil'), findsOneWidget);
    },
  );
}
