import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/announcement_model.dart';

/// Opens the local SQLite cache database for announcements.
Future<Database> openAnnouncementsCacheDb() async {
  final dir = await getDatabasesPath();
  return openDatabase(
    p.join(dir, 'announcements_cache.db'),
    version: 1,
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE announcements_cache(
          id INTEGER PRIMARY KEY,
          title TEXT NOT NULL,
          content TEXT NOT NULL,
          published_at TEXT NOT NULL,
          author TEXT NOT NULL,
          category TEXT NOT NULL,
          image_url TEXT
        )
      ''');
      await db.execute(
        'CREATE INDEX idx_announcements_id ON announcements_cache(id)',
      );
    },
  );
}

/// Local SQLite (with Web/memory fallback) cache for Stale-While-Revalidate.
class AnnouncementLocalCacheDataSource {
  AnnouncementLocalCacheDataSource({
    Future<Database> Function()? openDb,
    this.useInMemory = kIsWeb,
  }) : _openDb = openDb ?? openAnnouncementsCacheDb;

  final Future<Database> Function() _openDb;
  final bool useInMemory;
  final Map<int, AnnouncementModel> _memoryStore = {};

  Future<List<AnnouncementModel>> getCachedPage({
    int page = 1,
    int limit = 10,
  }) async {
    final offset = (page - 1) * limit;
    if (useInMemory) {
      final sorted = _memoryStore.values.toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      if (offset >= sorted.length) return const [];
      final end = (offset + limit).clamp(0, sorted.length);
      return sorted.sublist(offset, end);
    }

    final db = await _openDb();
    final rows = await db.query(
      'announcements_cache',
      orderBy: 'id ASC',
      limit: limit,
      offset: offset,
    );
    return rows.map(AnnouncementModel.fromMap).toList();
  }

  Future<AnnouncementModel?> getCachedById(int id) async {
    if (useInMemory) return _memoryStore[id];

    final db = await _openDb();
    final rows = await db.query(
      'announcements_cache',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AnnouncementModel.fromMap(rows.first);
  }

  Future<void> savePage(
    List<AnnouncementModel> items, {
    bool clearExisting = false,
  }) async {
    if (useInMemory) {
      if (clearExisting) _memoryStore.clear();
      for (final item in items) {
        _memoryStore[item.id] = item;
      }
      return;
    }

    final db = await _openDb();
    await db.transaction((txn) async {
      if (clearExisting) {
        await txn.delete('announcements_cache');
      }
      final batch = txn.batch();
      for (final item in items) {
        batch.insert(
          'announcements_cache',
          item.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<int> getCachedCount() async {
    if (useInMemory) return _memoryStore.length;

    final db = await _openDb();
    final rows = await db.rawQuery(
      'SELECT COUNT(*) as cnt FROM announcements_cache',
    );
    return (rows.first['cnt'] as num?)?.toInt() ?? 0;
  }
}
