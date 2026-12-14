import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/features/announcements/domain/entities/announcement.dart';
import 'package:clean_architecture/features/announcements/domain/usecases/get_announcement_detail.dart';
import 'package:clean_architecture/features/announcements/domain/usecases/get_announcements.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_announcement_repository.dart';

void main() {
  group('Announcement Use Cases Tests', () {
    final sampleItems = [
      Announcement(
        id: 1,
        title: 'UTS Ganjil',
        content: 'Jadwal UTS luring',
        publishedAt: DateTime(2026, 10, 10),
      ),
      Announcement(
        id: 2,
        title: 'Workshop Clean Architecture',
        content: 'Materi Riverpod',
        publishedAt: DateTime(2026, 10, 11),
      ),
      Announcement(
        id: 3,
        title: 'Pemeliharaan SIAKAD',
        content: 'Maintenance berkala',
        publishedAt: DateTime(2026, 10, 12),
      ),
    ];

    test(
      'Normal: GetAnnouncements mengembalikan seluruh daftar pengumuman',
      () async {
        // Arrange
        final repo = FakeAnnouncementRepository(items: sampleItems);
        final useCase = GetAnnouncements(repo);

        // Act
        final result = await useCase.call();

        // Assert
        expect(result.failure, isNull);
        expect(result.announcements.length, 3);
        expect(result.hasMore, isFalse);
        expect(result.announcements.first.title, 'UTS Ganjil');
      },
    );

    test(
      'Normal: GetAnnouncements mendukung pagination page dan limit',
      () async {
        // Arrange
        final repo = FakeAnnouncementRepository(items: sampleItems);
        final useCase = GetAnnouncements(repo);

        // Act
        final page1 = await useCase.call(page: 1, limit: 2);
        final page2 = await useCase.call(page: 2, limit: 2);

        // Assert
        expect(page1.announcements.length, 2);
        expect(page1.hasMore, isTrue);
        expect(page2.announcements.length, 1);
        expect(page2.hasMore, isFalse);
      },
    );

    test('Kasus Tepi: GetAnnouncements pada halaman di luar batas mengembalikan list kosong', () async {
      // Arrange
      final repo = FakeAnnouncementRepository(items: sampleItems);
      final useCase = GetAnnouncements(repo);

      // Act
      final pageOut = await useCase.call(page: 5, limit: 2);

      // Assert
      expect(pageOut.failure, isNull);
      expect(pageOut.announcements, isEmpty);
      expect(pageOut.hasMore, isFalse);
    });

    test('Kegagalan (Domain): GetAnnouncements meneruskan NetworkFailure saat gagal', () async {
      // Arrange
      final repo = FakeAnnouncementRepository(
        failure: const NetworkFailure('Koneksi timeout'),
      );
      final useCase = GetAnnouncements(repo);

      // Act
      final result = await useCase.call();

      // Assert
      expect(result.failure, isA<NetworkFailure>());
      expect(result.announcements, isEmpty);
    });

    test('Kegagalan (Exception): GetAnnouncements meneruskan Exception dari repository', () async {
      // Arrange
      final repo = FakeAnnouncementRepository(
        error: Exception('SocketException: Failed host lookup'),
      );
      final useCase = GetAnnouncements(repo);

      // Act
      final future = useCase.call();

      // Assert
      await expectLater(future, throwsA(isA<Exception>()));
    });

    test(
      'Normal: GetAnnouncementDetail mengembalikan detail yang cocok dengan ID',
      () async {
        // Arrange
        final repo = FakeAnnouncementRepository(items: sampleItems);
        final useCase = GetAnnouncementDetail(repo);

        // Act
        final result = await useCase.call(2);

        // Assert
        expect(result.failure, isNull);
        expect(result.announcement, isNotNull);
        expect(result.announcement!.title, 'Workshop Clean Architecture');
      },
    );

    test('Kasus Tepi: GetAnnouncementDetail menolak ID non-positif (0 / negatif) dengan ValidationFailure', () async {
      // Arrange
      final repo = FakeAnnouncementRepository(items: sampleItems);
      final useCase = GetAnnouncementDetail(repo);

      // Act
      final resultZero = await useCase.call(0);
      final resultNegative = await useCase.call(-5);

      // Assert
      expect(resultZero.failure, isA<ValidationFailure>());
      expect(resultZero.announcement, isNull);
      expect(resultNegative.failure, isA<ValidationFailure>());
      expect(resultNegative.announcement, isNull);
    });

    test('Kegagalan: GetAnnouncementDetail mengembalikan NotFoundFailure jika ID tidak ditemukan', () async {
      // Arrange
      final repo = FakeAnnouncementRepository(items: sampleItems);
      final useCase = GetAnnouncementDetail(repo);

      // Act
      final result = await useCase.call(999);

      // Assert
      expect(result.failure, isA<NotFoundFailure>());
      expect(result.announcement, isNull);
    });
  });
}
