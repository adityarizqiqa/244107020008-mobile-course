import 'package:clean_architecture/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:clean_architecture/features/notes/presentation/providers/notes_providers.dart';
import 'package:clean_architecture/main.dart';
import 'package:clean_architecture/routes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_announcement_repository.dart';
import 'fakes/fake_note_repository.dart';

void main() {
  testWidgets('App smoke test loads Clean Architecture navigation', (
    WidgetTester tester,
  ) async {
    final noteRepo = FakeNoteRepository();
    final announcementRepo = FakeAnnouncementRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteRepositoryProvider.overrideWithValue(noteRepo),
          announcementRepositoryProvider.overrideWithValue(announcementRepo),
        ],
        child: CleanArchitectureApp(routerConfig: createAppRouter()),
      ),
    );
    await tester.pumpAndSettle();

    // Pastikan navigasi tab Catatan dan Pengumuman tampil di layar
    expect(find.text('Catatan'), findsOneWidget);
    expect(find.text('Pengumuman'), findsOneWidget);
  });
}
