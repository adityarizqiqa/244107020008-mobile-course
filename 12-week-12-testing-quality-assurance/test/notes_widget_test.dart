import 'dart:async';

import 'package:clean_architecture/features/notes/domain/entities/note.dart';
import 'package:clean_architecture/features/notes/presentation/pages/notes_page.dart';
import 'package:clean_architecture/features/notes/presentation/providers/notes_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_note_repository.dart';

Widget _buildNotesApp(FakeNoteRepository repo) {
  return ProviderScope(
    overrides: [noteRepositoryProvider.overrideWithValue(repo)],
    child: const MaterialApp(home: NotesPage()),
  );
}

void main() {
  group('NotesPage Widget Tests', () {
    testWidgets(
      'Initial/Empty State: menampilkan tampilan awal saat belum ada catatan',
      (tester) async {
        // Arrange
        final repo = FakeNoteRepository(initialNotes: const []);

        // Act
        await tester.pumpWidget(_buildNotesApp(repo));
        await tester.pumpAndSettle();

        // Assert
        expect(
          find.byKey(const Key('notes_initial_empty_state')),
          findsOneWidget,
        );
        expect(find.text('Belum ada catatan.'), findsOneWidget);
        expect(find.byKey(const Key('add_note_fab')), findsOneWidget);
      },
    );

    testWidgets(
      'Loading & Error State: menampilkan loading indicator lalu pesan error saat repository gagal dan pulih saat retry',
      (tester) async {
        // Arrange
        final blocker = Completer<void>();
        final repo = FakeNoteRepository(
          error: Exception('Koneksi SQLite terputus'),
          fetchBlocker: blocker,
        );

        // Act: pump frame awal saat fetch sedang tertahan
        await tester.pumpWidget(_buildNotesApp(repo));
        await tester.pump();

        // Assert: indikator loading tampil sebelum future selesai
        expect(
          find.byKey(const Key('notes_loading_indicator')),
          findsOneWidget,
        );

        // Act: selesaikan blocker sehingga repository melempar Exception
        blocker.complete();
        await tester.pumpAndSettle();

        // Assert: pesan error tampil, tidak diam-diam jadi daftar kosong
        expect(find.byKey(const Key('notes_error_view')), findsOneWidget);
        expect(find.byKey(const Key('notes_error_text')), findsOneWidget);
        expect(find.textContaining('Koneksi SQLite terputus'), findsOneWidget);
        expect(
          find.byKey(const Key('notes_initial_empty_state')),
          findsNothing,
        );

        // Act: pulihkan repository dan tekan tombol Coba Lagi
        repo.error = null;
        await repo.addNote(title: 'Catatan Pemulihan', body: 'Berhasil dimuat');
        await tester.tap(find.byKey(const Key('notes_retry_button')));
        await tester.pumpAndSettle();

        // Assert: data catatan muncul setelah retry
        expect(find.text('Catatan Pemulihan'), findsOneWidget);
        expect(find.byKey(const Key('notes_error_view')), findsNothing);
      },
    );

    testWidgets(
      'Invalid Input Feedback: menolak input kosong/spasi di dialog dan menampilkan pesan validasi',
      (tester) async {
        // Arrange
        final repo = FakeNoteRepository();
        await tester.pumpWidget(_buildNotesApp(repo));
        await tester.pumpAndSettle();

        // Act: buka dialog tambah dan kirim judul hanya spasi
        await tester.tap(find.byKey(const Key('add_note_fab')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('note_editor_dialog')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('note_title_field')),
          '   ',
        );
        await tester.tap(find.byKey(const Key('note_submit_button')));
        await tester.pumpAndSettle();

        // Assert: dialog tetap terbuka, pesan validasi tampil, repository tetap kosong
        expect(find.byKey(const Key('note_editor_dialog')), findsOneWidget);
        expect(find.byKey(const Key('note_dialog_error_text')), findsOneWidget);
        expect(find.text('Judul catatan tidak boleh kosong.'), findsWidgets);
        expect(repo.currentItems, isEmpty);
      },
    );

    testWidgets(
      'Successful Interaction Flow: tambah, edit, sinkronisasi, dan hapus catatan via UI',
      (tester) async {
        // Arrange
        final repo = FakeNoteRepository(
          initialNotes: [
            Note(
              id: 1,
              title: 'Catatan Awal',
              body: 'Isi awal',
              updatedAt: DateTime(2026, 12, 10),
              dirty: false,
            ),
          ],
        );
        await tester.pumpWidget(_buildNotesApp(repo));
        await tester.pumpAndSettle();

        expect(find.text('Catatan Awal'), findsOneWidget);

        // Act 1: Tambah catatan baru
        await tester.tap(find.byKey(const Key('add_note_fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('note_title_field')),
          'Belajar Testing Flutter',
        );
        await tester.enterText(
          find.byKey(const Key('note_body_field')),
          'Unit, Widget, dan Integration Test',
        );
        await tester.tap(find.byKey(const Key('note_submit_button')));
        await tester.pumpAndSettle();

        // Assert 1: catatan baru tampil dan badge dirty bernilai 1
        expect(find.text('Belajar Testing Flutter'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);

        // Act 2: Sinkronisasi catatan dirty
        await tester.tap(find.byKey(const Key('notes_sync_button')));
        await tester.pumpAndSettle();

        // Assert 2: snackbar sukses tampil dan badge dirty hilang
        expect(find.text('1 catatan berhasil disinkronkan!'), findsOneWidget);

        // Act 3: Edit catatan pertama
        await tester.tap(find.byKey(const Key('note_menu_1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('note_edit_menu_item')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('note_title_field')),
          'Catatan Awal (Revisi)',
        );
        await tester.tap(find.byKey(const Key('note_submit_button')));
        await tester.pumpAndSettle();

        // Assert 3: judul terbarui muncul
        expect(find.text('Catatan Awal (Revisi)'), findsOneWidget);

        // Act 4: Hapus catatan pertama
        await tester.tap(find.byKey(const Key('note_menu_1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('note_delete_menu_item')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm_delete_button')));
        await tester.pumpAndSettle();

        // Assert 4: catatan yang dihapus tidak lagi tampil
        expect(find.text('Catatan Awal (Revisi)'), findsNothing);
        expect(find.text('Belajar Testing Flutter'), findsOneWidget);
      },
    );
  });
}
