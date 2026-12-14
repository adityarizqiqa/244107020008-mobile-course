import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/features/ai_assistant/domain/entities/chat_message.dart';
import 'package:clean_architecture/features/ai_assistant/domain/repositories/ai_repository.dart';
import 'package:clean_architecture/features/ai_assistant/domain/usecases/manage_api_key.dart';
import 'package:clean_architecture/features/ai_assistant/domain/usecases/sanitize_prompt.dart';
import 'package:clean_architecture/features/ai_assistant/domain/usecases/send_chat_message.dart';
import 'package:clean_architecture/features/announcements/domain/entities/announcement.dart';
import 'package:clean_architecture/features/notes/domain/entities/note.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAiRepository implements AiRepository {
  FakeAiRepository({
    this.cachedAnswer,
    this.usedToday = 0,
    this.dailyLimit = 20,
    this.apiKey = 'test-key',
    this.streamChunks = const ['Halo, ', 'ini jawaban AI.'],
    this.streamFailure,
  });

  String? cachedAnswer;
  int usedToday;
  int dailyLimit;
  String? apiKey;
  List<String> streamChunks;
  Failure? streamFailure;
  String? lastReceivedPrompt;
  String? lastReceivedContext;
  bool streamCalled = false;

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
    streamCalled = true;
    lastReceivedPrompt = sanitizedPrompt;
    lastReceivedContext = campusContext;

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
    return (apiKey: apiKey, failure: null);
  }

  @override
  Future<({bool success, Failure? failure})> saveApiKey(String key) async {
    apiKey = key;
    return (success: true, failure: null);
  }

  @override
  Future<({bool success, Failure? failure})> deleteApiKey() async {
    apiKey = null;
    return (success: true, failure: null);
  }

  @override
  Future<({AiQuotaStatus status, Failure? failure})> getQuotaStatus() async {
    return (
      status: AiQuotaStatus(usedToday: usedToday, dailyLimit: dailyLimit),
      failure: null,
    );
  }
}

void main() {
  final sampleNotes = [
    Note(
      id: 1,
      title: 'Persiapan UTS Mobile',
      body: 'Pelajari Riverpod dan Clean Architecture.',
      updatedAt: DateTime(2026, 12, 1),
    ),
  ];

  final sampleAnnouncements = [
    Announcement(
      id: 1,
      title: 'Jadwal UTS Ganjil',
      content: 'UTS dimulai tanggal 19 Oktober secara luring.',
      publishedAt: DateTime(2026, 12, 1),
    ),
  ];

  group('SanitizePrompt PII Masking Tests', () {
    const sanitizer = SanitizePrompt();

    test('Menyensor NIK 16 digit, nomor telepon, dan email', () {
      const input =
          'NIK saya 3573012345678901, HP 081234567890, '
          'alt +62 812-9876-5432, email budi@polinema.ac.id';

      final result = sanitizer(input);

      expect(result.hasSensitiveData, isTrue);
      expect(result.sanitized, isNot(contains('3573012345678901')));
      expect(result.sanitized, isNot(contains('081234567890')));
      expect(result.sanitized, isNot(contains('9876-5432')));
      expect(result.sanitized, isNot(contains('budi@polinema.ac.id')));
      expect(
        RegExp(r'\[DATA_DISENSOR\]').allMatches(result.sanitized).length,
        4,
      );
    });

    test('Teks normal tanpa PII tidak diubah dan flag false', () {
      const input = 'Kapan jadwal UTS mata kuliah Pemrograman Mobile?';
      final result = sanitizer(input);
      expect(result.hasSensitiveData, isFalse);
      expect(result.sanitized, input);
    });
  });

  group('ManageApiKey Use Case Tests', () {
    test('Menolak API Key kosong dengan ValidationFailure', () async {
      final repo = FakeAiRepository();
      final useCase = ManageApiKey(repo);

      final result = await useCase.saveApiKey('   ');
      expect(result.success, isFalse);
      expect(result.failure, isA<ValidationFailure>());
    });

    test('Menyimpan API Key valid setelah di-trim', () async {
      final repo = FakeAiRepository(apiKey: null);
      final useCase = ManageApiKey(repo);

      final result = await useCase.saveApiKey('  AIzaTestKey123  ');
      expect(result.success, isTrue);
      expect(repo.apiKey, 'AIzaTestKey123');
    });
  });

  group('SendChatMessage Use Case Tests', () {
    test('Menolak prompt kosong dengan ValidationFailure', () async {
      final repo = FakeAiRepository();
      final useCase = SendChatMessage(repo);

      final events = await useCase(
        rawPrompt: '   ',
        notes: sampleNotes,
        announcements: sampleAnnouncements,
      ).toList();

      expect(events.single.failure, isA<ValidationFailure>());
      expect(repo.streamCalled, isFalse);
    });

    test(
      'Mengembalikan QuotaExceededFailure saat kuota harian habis',
      () async {
        final repo = FakeAiRepository(usedToday: 20, dailyLimit: 20);
        final useCase = SendChatMessage(repo);

        final events = await useCase(
          rawPrompt: 'Ringkas catatan',
          notes: sampleNotes,
          announcements: sampleAnnouncements,
        ).toList();

        expect(events.single.failure, isA<QuotaExceededFailure>());
        expect(repo.streamCalled, isFalse);
      },
    );

    test(
      'Mengembalikan cache lokal tanpa memanggil API walau kuota habis',
      () async {
        final repo = FakeAiRepository(
          usedToday: 20,
          dailyLimit: 20,
          cachedAnswer: 'Jawaban dari cache SQLite.',
        );
        final useCase = SendChatMessage(repo);

        final events = await useCase(
          rawPrompt: 'Ringkas catatan',
          notes: sampleNotes,
          announcements: sampleAnnouncements,
        ).toList();

        expect(events.single.failure, isNull);
        expect(events.single.isFromCache, isTrue);
        expect(events.single.textChunk, 'Jawaban dari cache SQLite.');
        expect(repo.streamCalled, isFalse);
      },
    );

    test('Menyensor PII sebelum memanggil stream repository', () async {
      final repo = FakeAiRepository();
      final useCase = SendChatMessage(repo);

      final events = await useCase(
        rawPrompt: 'Hubungi 081234567890 untuk UTS',
        notes: sampleNotes,
        announcements: sampleAnnouncements,
      ).toList();

      expect(repo.streamCalled, isTrue);
      expect(repo.lastReceivedPrompt, 'Hubungi [DATA_DISENSOR] untuk UTS');
      expect(repo.lastReceivedContext, contains('Persiapan UTS Mobile'));
      expect(events.map((e) => e.textChunk).join(), 'Halo, ini jawaban AI.');
    });

    test(
      'Mode Offline melakukan pencarian lokal Notes & Announcements',
      () async {
        final repo = FakeAiRepository();
        final useCase = SendChatMessage(repo);

        final events = await useCase(
          rawPrompt: 'jadwal UTS',
          notes: sampleNotes,
          announcements: sampleAnnouncements,
          offlineMode: true,
        ).toList();

        expect(repo.streamCalled, isFalse);
        expect(events.single.isOfflineFallback, isTrue);
        expect(events.single.textChunk, contains('Persiapan UTS Mobile'));
        expect(events.single.textChunk, contains('Jadwal UTS Ganjil'));
      },
    );
  });
}
