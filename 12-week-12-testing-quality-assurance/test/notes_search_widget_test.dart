import 'package:clean_architecture/features/notes/domain/entities/note.dart';
import 'package:clean_architecture/features/notes/presentation/pages/notes_page.dart';
import 'package:clean_architecture/features/notes/presentation/providers/notes_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_note_repository.dart';

void main() {
  testWidgets(
    'Menampilkan search empty state dan tombol reset memulihkan daftar catatan',
    (tester) async {
      // Arrange
      final repo = FakeNoteRepository(
        initialNotes: [
          Note(
            id: 1,
            title: 'Praktikum Flutter Riverpod',
            body: 'Implementasi Clean Architecture',
            updatedAt: DateTime(2026, 11, 16),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [noteRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: NotesPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Assert initial
      expect(find.text('Praktikum Flutter Riverpod'), findsOneWidget);

      // Act: ketikkan kata kunci yang tidak cocok
      final searchField = find.byKey(const Key('notes_search_field'));
      expect(searchField, findsOneWidget);
      await tester.enterText(searchField, 'KataKunciYangPastiTidakAda123');
      await tester.pumpAndSettle();

      // Assert empty search state
      expect(find.text('Praktikum Flutter Riverpod'), findsNothing);
      expect(find.text('Tidak ada catatan ditemukan'), findsOneWidget);
      expect(find.byKey(const Key('notes_search_empty_state')), findsOneWidget);
      expect(
        find.byKey(const Key('notes_reset_search_button')),
        findsOneWidget,
      );

      // Act: tekan Reset Pencarian
      await tester.tap(find.byKey(const Key('notes_reset_search_button')));
      await tester.pumpAndSettle();

      // Assert restored list
      expect(find.text('Praktikum Flutter Riverpod'), findsOneWidget);
      expect(find.byKey(const Key('notes_search_empty_state')), findsNothing);
    },
  );
}
