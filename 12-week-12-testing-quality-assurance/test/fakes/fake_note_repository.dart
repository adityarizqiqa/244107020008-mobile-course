import 'dart:async';

import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/features/notes/domain/entities/note.dart';
import 'package:clean_architecture/features/notes/domain/repositories/note_repository.dart';

/// Controllable in-memory fake for [NoteRepository].
///
/// Supports:
/// - **Success mode**: returns seeded/mutated in-memory [Note] items.
/// - **Exception mode** ([error] != null): throws the configured [Exception]
///   so callers/tests verify failures never silently become empty lists.
/// - **Domain failure mode** ([failure] != null): returns the domain [Failure].
/// - **Loading gate** ([fetchBlocker]): pauses [fetchNotes] deterministically
///   without `Future.delayed` timers.
class FakeNoteRepository implements NoteRepository {
  FakeNoteRepository({
    List<Note> initialNotes = const [],
    this.error,
    this.failure,
    this.fetchBlocker,
  }) : _items = List<Note>.from(initialNotes) {
    final maxId = _items.fold<int>(
      0,
      (prev, note) => (note.id ?? 0) > prev ? note.id! : prev,
    );
    _nextId = maxId + 1;
  }

  final List<Note> _items;
  Exception? error;
  Failure? failure;
  Completer<void>? fetchBlocker;
  int _nextId = 1;

  List<Note> get currentItems => List.unmodifiable(_items);

  @override
  Future<({List<Note> notes, Failure? failure})> fetchNotes() async {
    if (fetchBlocker != null && !fetchBlocker!.isCompleted) {
      await fetchBlocker!.future;
    }
    if (error != null) {
      throw error!;
    }
    if (failure != null) {
      return (notes: const <Note>[], failure: failure);
    }
    final sorted = List<Note>.from(_items)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return (notes: sorted, failure: null);
  }

  @override
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  }) async {
    if (error != null) {
      throw error!;
    }
    if (failure != null) {
      return (note: null, failure: failure);
    }
    final created = Note(
      id: _nextId++,
      title: title,
      body: body,
      updatedAt: DateTime(2026, 12, 14, 12, 0).add(Duration(minutes: _nextId)),
      dirty: true,
    );
    _items.insert(0, created);
    return (note: created, failure: null);
  }

  @override
  Future<({Note? note, Failure? failure})> updateNote({
    required int id,
    required String title,
    String body = '',
  }) async {
    if (error != null) {
      throw error!;
    }
    if (failure != null) {
      return (note: null, failure: failure);
    }
    final index = _items.indexWhere((n) => n.id == id);
    if (index == -1) {
      return (
        note: null,
        failure: const NotFoundFailure('Catatan tidak ditemukan'),
      );
    }
    final updated = _items[index].copyWith(
      title: title,
      body: body,
      updatedAt: DateTime(2026, 12, 14, 13, 0),
      dirty: true,
    );
    _items[index] = updated;
    return (note: updated, failure: null);
  }

  @override
  Future<({bool success, Failure? failure})> deleteNote(int id) async {
    if (error != null) {
      throw error!;
    }
    if (failure != null) {
      return (success: false, failure: failure);
    }
    final beforeCount = _items.length;
    _items.removeWhere((n) => n.id == id);
    if (_items.length == beforeCount) {
      return (
        success: false,
        failure: const NotFoundFailure('Catatan tidak ditemukan'),
      );
    }
    return (success: true, failure: null);
  }

  @override
  Future<({int count, Failure? failure})> countDirty() async {
    if (error != null) {
      throw error!;
    }
    if (failure != null) {
      return (count: 0, failure: failure);
    }
    return (count: _items.where((n) => n.dirty).length, failure: null);
  }

  @override
  Future<({int syncedCount, Failure? failure})> syncNotes() async {
    if (error != null) {
      throw error!;
    }
    if (failure != null) {
      return (syncedCount: 0, failure: failure);
    }
    var synced = 0;
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].dirty) {
        _items[i] = _items[i].copyWith(dirty: false);
        synced++;
      }
    }
    return (syncedCount: synced, failure: null);
  }
}
