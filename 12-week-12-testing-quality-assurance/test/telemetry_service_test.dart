import 'package:clean_architecture/core/telemetry/telemetry_service.dart';
import 'package:clean_architecture/features/notes/domain/entities/note.dart';
import 'package:clean_architecture/features/notes/presentation/pages/notes_page.dart';
import 'package:clean_architecture/features/notes/presentation/providers/notes_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_note_repository.dart';

class _LoggedEvent {
  const _LoggedEvent(this.name, this.parameters);

  final String name;
  final Map<String, Object>? parameters;
}

class _FakeTelemetryService implements TelemetryService {
  final List<_LoggedEvent> events = [];
  final List<Object> nonFatalErrors = [];

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    events.add(_LoggedEvent(name, parameters));
  }

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  }) async {
    nonFatalErrors.add(error);
  }

  @override
  void triggerTestCrash() {}
}

void main() {
  test('telemetryServiceProvider menggunakan NoopTelemetryService saat Firebase belum aktif', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(
      container.read(telemetryServiceProvider),
      isA<NoopTelemetryService>(),
    );
  });

  testWidgets(
    'Sinkronisasi catatan mencatat event non-PII notes_synced tanpa isi catatan',
    (tester) async {
      final fakeRepo = FakeNoteRepository(
        initialNotes: [
          Note(
            id: 1,
            title: 'Rahasia Judul Catatan',
            body: 'Isi pribadi tidak boleh ke analytics',
            updatedAt: DateTime(2026, 12, 1),
            dirty: true,
          ),
        ],
      );
      final fakeTelemetry = _FakeTelemetryService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            noteRepositoryProvider.overrideWithValue(fakeRepo),
            telemetryServiceProvider.overrideWithValue(fakeTelemetry),
          ],
          child: const MaterialApp(home: NotesPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('notes_sync_button')));
      await tester.pumpAndSettle();

      expect(fakeTelemetry.events.length, 1);
      expect(fakeTelemetry.events.first.name, 'notes_synced');
      expect(fakeTelemetry.events.first.parameters, {
        'screen_name': 'notes',
        'status': 'success',
      });
    },
  );
}
