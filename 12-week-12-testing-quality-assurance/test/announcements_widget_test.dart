import 'dart:async';

import 'package:clean_architecture/features/announcements/domain/entities/announcement.dart';
import 'package:clean_architecture/features/announcements/presentation/pages/announcements_page.dart';
import 'package:clean_architecture/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_announcement_repository.dart';

Widget _buildAnnouncementsApp(FakeAnnouncementRepository repo) {
  return ProviderScope(
    overrides: [announcementRepositoryProvider.overrideWithValue(repo)],
    child: const MaterialApp(home: AnnouncementsPage()),
  );
}

void main() {
  group('AnnouncementsPage Widget Tests', () {
    testWidgets(
      'Initial/Empty State: menampilkan pesan kosong saat belum ada pengumuman',
      (tester) async {
        // Arrange
        final repo = FakeAnnouncementRepository(items: const []);

        // Act
        await tester.pumpWidget(_buildAnnouncementsApp(repo));
        await tester.pumpAndSettle();

        // Assert
        expect(
          find.byKey(const Key('announcements_empty_state')),
          findsOneWidget,
        );
        expect(find.text('Belum ada pengumuman tersedia.'), findsOneWidget);
      },
    );

    testWidgets(
      'Loading & Error State: menampilkan indikator loading lalu pesan error saat gagal dan pulih saat retry',
      (tester) async {
        // Arrange
        final blocker = Completer<void>();
        final repo = FakeAnnouncementRepository(
          items: [
            Announcement(
              id: 1,
              title: 'Pengumuman Tersedia Setelah Retry',
              content: 'Isi pengumuman kampus',
              publishedAt: DateTime(2026, 12, 14),
            ),
          ],
          error: Exception('HTTP 503 Service Unavailable'),
          fetchBlocker: blocker,
        );

        // Act: pump saat loadInitial sedang menunggu blocker
        await tester.pumpWidget(_buildAnnouncementsApp(repo));
        await tester.pump();

        // Assert: indikator loading tampil
        expect(
          find.byKey(const Key('announcements_loading_indicator')),
          findsOneWidget,
        );

        // Act: selesaikan blocker agar repository melempar Exception
        blocker.complete();
        await tester.pumpAndSettle();

        // Assert: view error tampil, bukan empty state
        expect(
          find.byKey(const Key('announcements_error_view')),
          findsOneWidget,
        );
        expect(
          find.textContaining('HTTP 503 Service Unavailable'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('announcements_empty_state')),
          findsNothing,
        );

        // Act: pulihkan repository dan tekan Coba Lagi
        repo.error = null;
        await tester.tap(find.byKey(const Key('announcements_retry_button')));
        await tester.pump();
        await tester.pumpAndSettle();

        // Assert: pengumuman tampil di daftar
        expect(repo.requestedPages, [1, 1]);
        expect(find.byKey(const Key('announcements_error_view')), findsNothing);
        expect(find.text('Pengumuman Tersedia Setelah Retry'), findsOneWidget);
        expect(find.text('Pengumuman Tersedia Setelah Retry'), findsOneWidget);
      },
    );
  });
}
