import 'package:clean_architecture/features/ai_assistant/presentation/providers/ai_providers.dart';
import 'package:clean_architecture/features/announcements/domain/entities/announcement.dart';
import 'package:clean_architecture/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:clean_architecture/features/notes/presentation/providers/notes_providers.dart';
import 'package:clean_architecture/main.dart';
import 'package:clean_architecture/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/fakes/fake_ai_repository.dart';
import '../test/fakes/fake_announcement_repository.dart';
import '../test/fakes/fake_note_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('End-to-End Application Flow Integration Tests', () {
    testWidgets(
      'Alur utama: buka aplikasi -> validasi input kosong -> tambah & cari catatan -> sinkronisasi -> navigasi ke Pengumuman & detail',
      (tester) async {
        // Arrange: siapkan fake repositories agar E2E berjalan deterministik
        final noteRepo = FakeNoteRepository();
        final announcementRepo = FakeAnnouncementRepository(
          items: [
            Announcement(
              id: 1,
              title: 'Jadwal Ujian Akhir Semester Ganjil',
              content:
                  'Pelaksanaan UAS dimulai pekan depan sesuai jadwal akademik.',
              publishedAt: DateTime(2026, 12, 14, 9, 0),
              author: 'Bagian Akademik JTI',
              category: 'Akademik',
            ),
          ],
        );
        final aiRepo = FakeAiRepository(
          cachedAnswer: 'Anda memiliki 1 catatan dan 1 pengumuman UAS.',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              noteRepositoryProvider.overrideWithValue(noteRepo),
              announcementRepositoryProvider.overrideWithValue(
                announcementRepo,
              ),
              aiRepositoryProvider.overrideWithValue(aiRepo),
            ],
            child: CleanArchitectureApp(routerConfig: createAppRouter()),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Verifikasi halaman awal (Empty State Catatan)
        expect(
          find.byKey(const Key('notes_initial_empty_state')),
          findsOneWidget,
        );

        // 2. Buka dialog tambah catatan dan uji umpan balik input tidak valid
        await tester.tap(find.byKey(const Key('add_note_fab')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('note_title_field')),
          '   ',
        );
        await tester.tap(find.byKey(const Key('note_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('note_dialog_error_text')), findsOneWidget);

        // 3. Isi catatan valid dan simpan
        await tester.enterText(
          find.byKey(const Key('note_title_field')),
          'Persiapan Presentasi QA',
        );
        await tester.enterText(
          find.byKey(const Key('note_body_field')),
          'Menyiapkan unit test, widget test, dan integration test.',
        );
        await tester.tap(find.byKey(const Key('note_submit_button')));
        await tester.pumpAndSettle();

        // Verifikasi catatan baru tampil di layar
        expect(find.text('Persiapan Presentasi QA'), findsOneWidget);
        expect(
          find.byKey(const Key('notes_initial_empty_state')),
          findsNothing,
        );

        // 4. Cari catatan di search bar lalu reset
        await tester.enterText(
          find.byKey(const Key('notes_search_field')),
          'Presentasi',
        );
        await tester.pumpAndSettle();
        expect(find.text('Persiapan Presentasi QA'), findsOneWidget);

        await tester.tap(find.byKey(const Key('notes_search_clear_button')));
        await tester.pumpAndSettle();

        // 5. Sinkronisasi catatan dirty
        await tester.tap(find.byKey(const Key('notes_sync_button')));
        await tester.pumpAndSettle();
        expect(find.text('1 catatan berhasil disinkronkan!'), findsOneWidget);

        // 6. Pindah tab ke Pengumuman via Bottom NavigationBar (GoRouter)
        await tester.tap(find.byKey(const Key('nav_announcements_tab')));
        await tester.pumpAndSettle();

        expect(find.text('Jadwal Ujian Akhir Semester Ganjil'), findsOneWidget);

        // 7. Buka detail pengumuman
        await tester.tap(find.byKey(const Key('announcement_card_1')));
        await tester.pumpAndSettle();

        expect(find.text('Detail Pengumuman'), findsOneWidget);
        expect(
          find.text(
            'Pelaksanaan UAS dimulai pekan depan sesuai jadwal akademik.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
