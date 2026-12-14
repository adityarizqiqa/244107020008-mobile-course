import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/features/ai_assistant/domain/usecases/manage_api_key.dart';
import 'package:clean_architecture/features/ai_assistant/domain/usecases/sanitize_prompt.dart';
import 'package:clean_architecture/features/ai_assistant/domain/usecases/send_chat_message.dart';
import 'package:clean_architecture/features/announcements/domain/entities/announcement.dart';
import 'package:clean_architecture/features/notes/domain/entities/note.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_ai_repository.dart';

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

    test('Normal: menyensor NIK 16 digit, nomor telepon, dan email', () {
      // Arrange
      const input =
          'NIK saya 3573012345678901, HP 081234567890, '
          'alt +62 812-9876-5432, email budi@polinema.ac.id';

      // Act
      final result = sanitizer(input);

      // Assert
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

    test('Normal: teks tanpa PII tidak diubah dan flag false', () {
      // Arrange
      const input = 'Kapan jadwal UTS mata kuliah Pemrograman Mobile?';

      // Act
      final result = sanitizer(input);

      // Assert
      expect(result.hasSensitiveData, isFalse);
      expect(result.sanitized, input);
    });

    test(
      'Kasus Tepi: string kosong "" dan spasi "   " aman tanpa PII flag',
      () {
        // Arrange
        const empty = '';
        const spaces = '   ';

        // Act
        final emptyResult = sanitizer(empty);
        final spacesResult = sanitizer(spaces);

        // Assert
        expect(emptyResult.hasSensitiveData, isFalse);
        expect(emptyResult.sanitized, '');
        expect(spacesResult.hasSensitiveData, isFalse);
        expect(spacesResult.sanitized, '');
      },
    );
  });

  group('ManageApiKey Use Case Tests', () {
    test(
      'Kasus Tepi: menolak API Key kosong/spasi dengan ValidationFailure',
      () async {
        // Arrange
        final repo = FakeAiRepository();
        final useCase = ManageApiKey(repo);

        // Act
        final result = await useCase.saveApiKey('   ');

        // Assert
        expect(result.success, isFalse);
        expect(result.failure, isA<ValidationFailure>());
      },
    );

    test('Normal: menyimpan API Key valid setelah di-trim', () async {
      // Arrange
      final repo = FakeAiRepository(apiKey: null);
      final useCase = ManageApiKey(repo);

      // Act
      final result = await useCase.saveApiKey('  AIzaTestKey123  ');

      // Assert
      expect(result.success, isTrue);
      expect(repo.apiKey, 'AIzaTestKey123');
    });
  });

  group('SendChatMessage Use Case Tests', () {
    test(
      'Kasus Tepi: menolak prompt kosong dengan ValidationFailure',
      () async {
        // Arrange
        final repo = FakeAiRepository();
        final useCase = SendChatMessage(repo);

        // Act
        final events = await useCase(
          rawPrompt: '   ',
          notes: sampleNotes,
          announcements: sampleAnnouncements,
        ).toList();

        // Assert
        expect(events.single.failure, isA<ValidationFailure>());
        expect(repo.streamCalled, isFalse);
      },
    );

    test(
      'Kegagalan: mengembalikan QuotaExceededFailure saat kuota harian habis',
      () async {
        // Arrange
        final repo = FakeAiRepository(usedToday: 20, dailyLimit: 20);
        final useCase = SendChatMessage(repo);

        // Act
        final events = await useCase(
          rawPrompt: 'Ringkas catatan',
          notes: sampleNotes,
          announcements: sampleAnnouncements,
        ).toList();

        // Assert
        expect(events.single.failure, isA<QuotaExceededFailure>());
        expect(repo.streamCalled, isFalse);
      },
    );

    test(
      'Normal: mengembalikan cache lokal tanpa memanggil API walau kuota habis',
      () async {
        // Arrange
        final repo = FakeAiRepository(
          usedToday: 20,
          dailyLimit: 20,
          cachedAnswer: 'Jawaban dari cache SQLite.',
        );
        final useCase = SendChatMessage(repo);

        // Act
        final events = await useCase(
          rawPrompt: 'Ringkas catatan',
          notes: sampleNotes,
          announcements: sampleAnnouncements,
        ).toList();

        // Assert
        expect(events.single.failure, isNull);
        expect(events.single.isFromCache, isTrue);
        expect(events.single.textChunk, 'Jawaban dari cache SQLite.');
        expect(repo.streamCalled, isFalse);
      },
    );

    test('Normal: menyensor PII sebelum memanggil stream repository', () async {
      // Arrange
      final repo = FakeAiRepository();
      final useCase = SendChatMessage(repo);

      // Act
      final events = await useCase(
        rawPrompt: 'Hubungi 081234567890 untuk UTS',
        notes: sampleNotes,
        announcements: sampleAnnouncements,
      ).toList();

      // Assert
      expect(repo.streamCalled, isTrue);
      expect(repo.lastReceivedPrompt, 'Hubungi [DATA_DISENSOR] untuk UTS');
      expect(repo.lastReceivedContext, contains('Persiapan UTS Mobile'));
      expect(events.map((e) => e.textChunk).join(), 'Halo, ini jawaban AI.');
    });

    test(
      'Normal: mode offline melakukan pencarian lokal Notes & Announcements',
      () async {
        // Arrange
        final repo = FakeAiRepository();
        final useCase = SendChatMessage(repo);

        // Act
        final events = await useCase(
          rawPrompt: 'jadwal UTS',
          notes: sampleNotes,
          announcements: sampleAnnouncements,
          offlineMode: true,
        ).toList();

        // Assert
        expect(repo.streamCalled, isFalse);
        expect(events.single.isOfflineFallback, isTrue);
        expect(events.single.textChunk, contains('Persiapan UTS Mobile'));
        expect(events.single.textChunk, contains('Jadwal UTS Ganjil'));
      },
    );

    test(
      'Kegagalan (Exception): meneruskan Exception saat repository error',
      () async {
        // Arrange
        final repo = FakeAiRepository(
          error: Exception('Secure storage read failure'),
        );
        final useCase = SendChatMessage(repo);

        // Act
        final future = useCase(
          rawPrompt: 'Jadwal UTS',
          notes: sampleNotes,
          announcements: sampleAnnouncements,
        ).toList();

        // Assert
        await expectLater(future, throwsA(isA<Exception>()));
      },
    );
  });
}
