import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/features/notes/domain/entities/note.dart';
import 'package:clean_architecture/features/notes/domain/usecases/add_note.dart';
import 'package:clean_architecture/features/notes/domain/usecases/delete_note.dart';
import 'package:clean_architecture/features/notes/domain/usecases/get_notes.dart';
import 'package:clean_architecture/features/notes/domain/usecases/sync_notes.dart';
import 'package:clean_architecture/features/notes/domain/usecases/update_note.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_note_repository.dart';

void main() {
  group('GetNotes Use Case Tests', () {
    test('Normal: meneruskan daftar catatan dari FakeNoteRepository', () async {
      // Arrange
      final repo = FakeNoteRepository(
        initialNotes: [
          Note(id: 1, title: 'Catatan A', updatedAt: DateTime(2026, 9, 27)),
        ],
      );
      final useCase = GetNotes(repo);

      // Act
      final result = await useCase.call();

      // Assert
      expect(result.failure, isNull);
      expect(result.notes.length, 1);
      expect(result.notes.first.title, 'Catatan A');
    });

    test(
      'Kegagalan (Domain): meneruskan LocalFailure tanpa melempar',
      () async {
        // Arrange
        final repo = FakeNoteRepository(
          failure: const LocalFailure('db locked (simulasi)'),
        );
        final useCase = GetNotes(repo);

        // Act
        final result = await useCase.call();

        // Assert
        expect(result.failure, isA<LocalFailure>());
        expect(result.notes, isEmpty);
      },
    );

    test('Kegagalan (Exception): meneruskan Exception dari repository tanpa berubah jadi daftar kosong', () async {
      // Arrange
      final repo = FakeNoteRepository(
        error: Exception('SQLite read error: disk I/O failure'),
      );
      final useCase = GetNotes(repo);

      // Act
      final future = useCase.call();

      // Assert
      await expectLater(future, throwsA(isA<Exception>()));
    });
  });

  group('AddNote Use Case Validation & Execution Tests', () {
    test(
      'Kasus Tepi: menolak judul string kosong "" dengan ValidationFailure',
      () async {
        // Arrange
        final repo = FakeNoteRepository();
        final useCase = AddNote(repo);

        // Act
        final result = await useCase.call(title: '', body: 'Deskripsi');

        // Assert
        expect(result.failure, isA<ValidationFailure>());
        expect(result.note, isNull);
        expect(result.failure!.message, contains('tidak boleh kosong'));
      },
    );

    test(
      'Kasus Tepi: menolak judul hanya spasi "   " dengan ValidationFailure',
      () async {
        // Arrange
        final repo = FakeNoteRepository();
        final useCase = AddNote(repo);

        // Act
        final result = await useCase.call(title: '   ', body: 'Deskripsi');

        // Assert
        expect(result.failure, isA<ValidationFailure>());
        expect(result.note, isNull);
        expect(result.failure!.message, contains('tidak boleh kosong'));
      },
    );

    test('Normal: berhasil menambahkan catatan dengan judul valid dan men-trim whitespace', () async {
      // Arrange
      final repo = FakeNoteRepository();
      final useCase = AddNote(repo);

      // Act
      final result = await useCase.call(
        title: '  Catatan Baru  ',
        body: '  Isi catatan  ',
      );

      // Assert
      expect(result.failure, isNull);
      expect(result.note, isNotNull);
      expect(result.note!.title, 'Catatan Baru');
      expect(result.note!.body, 'Isi catatan');
      expect(result.note!.dirty, isTrue);
    });

    test(
      'Kegagalan (Exception): meneruskan Exception saat penyimpanan gagal',
      () async {
        // Arrange
        final repo = FakeNoteRepository(
          error: Exception('Write constraint failed'),
        );
        final useCase = AddNote(repo);

        // Act
        final future = useCase.call(title: 'Catatan Valid', body: 'Isi');

        // Assert
        await expectLater(future, throwsA(isA<Exception>()));
      },
    );
  });

  group('UpdateNote, DeleteNote & SyncNotes Tests', () {
    test(
      'Kasus Tepi: UpdateNote menolak ID non-positif dengan ValidationFailure',
      () async {
        // Arrange
        final repo = FakeNoteRepository();
        final useCase = UpdateNote(repo);

        // Act
        final result = await useCase.call(
          id: -1,
          title: 'Judul Baru',
          body: 'Deskripsi',
        );

        // Assert
        expect(result.note, isNull);
        expect(result.failure, isA<ValidationFailure>());
        expect(result.failure?.message, contains('ID catatan tidak valid'));
      },
    );

    test('Kasus Tepi: UpdateNote menolak judul hanya spasi dengan ValidationFailure', () async {
      // Arrange
      final repo = FakeNoteRepository();
      final useCase = UpdateNote(repo);

      // Act
      final result = await useCase.call(id: 1, title: '   ', body: 'Deskripsi');

      // Assert
      expect(result.note, isNull);
      expect(result.failure, isA<ValidationFailure>());
      expect(result.failure?.message, contains('tidak boleh kosong'));
    });

    test('Normal: UpdateNote memperbarui catatan yang ada', () async {
      // Arrange
      final repo = FakeNoteRepository(
        initialNotes: [
          Note(id: 1, title: 'Judul Lama', updatedAt: DateTime(2026, 12, 1)),
        ],
      );
      final useCase = UpdateNote(repo);

      // Act
      final result = await useCase.call(
        id: 1,
        title: 'Judul Terbarui',
        body: 'Isi Baru',
      );

      // Assert
      expect(result.failure, isNull);
      expect(result.note, isNotNull);
      expect(result.note!.title, 'Judul Terbarui');
      expect(result.note!.body, 'Isi Baru');
    });

    test(
      'Kasus Tepi: DeleteNote menolak ID 0 dengan ValidationFailure',
      () async {
        // Arrange
        final repo = FakeNoteRepository();
        final useCase = DeleteNote(repo);

        // Act
        final result = await useCase.call(0);

        // Assert
        expect(result.success, isFalse);
        expect(result.failure, isA<ValidationFailure>());
        expect(result.failure?.message, contains('ID catatan tidak valid'));
      },
    );

    test('Normal: SyncNotes membersihkan dirty flag semua catatan', () async {
      // Arrange
      final repo = FakeNoteRepository(
        initialNotes: [
          Note(
            id: 1,
            title: 'Draft 1',
            updatedAt: DateTime(2026, 12, 1),
            dirty: true,
          ),
          Note(
            id: 2,
            title: 'Draft 2',
            updatedAt: DateTime(2026, 12, 2),
            dirty: false,
          ),
        ],
      );
      final useCase = SyncNotes(repo);

      // Act
      final result = await useCase.call();
      final dirtyAfter = await repo.countDirty();

      // Assert
      expect(result.failure, isNull);
      expect(result.syncedCount, 1);
      expect(dirtyAfter.count, 0);
    });
  });
}
