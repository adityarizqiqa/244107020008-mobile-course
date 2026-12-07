import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens the local SQLite database for AI response cache and daily quota.
Future<Database> openAiCacheDb() async {
  final dir = await getDatabasesPath();
  return openDatabase(
    p.join(dir, 'ai_assistant_cache.db'),
    version: 1,
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE ai_cache(
          prompt_hash TEXT PRIMARY KEY,
          response TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE ai_quota(
          date_key TEXT PRIMARY KEY,
          request_count INTEGER NOT NULL DEFAULT 0
        )
      ''');
    },
  );
}

/// Local SQLite (with Web in-memory fallback) datasource for AI caching & quota.
class AiLocalCacheDataSource {
  AiLocalCacheDataSource({Future<Database> Function()? openDb})
    : _openDb = openDb ?? openAiCacheDb;

  final Future<Database> Function() _openDb;

  static final Map<String, String> _webCache = {};
  static final Map<String, int> _webQuota = {};

  /// Computes a deterministic SHA-256 hash from normalized prompt + context.
  String computePromptHash({
    required String prompt,
    required String campusContext,
  }) {
    final normalized = '${prompt.trim().toLowerCase()}|${campusContext.trim()}';
    return sha256.convert(utf8.encode(normalized)).toString();
  }

  Future<String?> getCachedResponse(String hash) async {
    if (kIsWeb) return _webCache[hash];

    final db = await _openDb();
    final rows = await db.query(
      'ai_cache',
      columns: ['response'],
      where: 'prompt_hash = ?',
      whereArgs: [hash],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['response'] as String?;
  }

  Future<void> saveCachedResponse(String hash, String response) async {
    if (kIsWeb) {
      _webCache[hash] = response;
      return;
    }

    final db = await _openDb();
    await db.insert('ai_cache', {
      'prompt_hash': hash,
      'response': response,
      'created_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> getQuotaUsedToday() async {
    final key = _todayDateKey();
    if (kIsWeb) return _webQuota[key] ?? 0;

    final db = await _openDb();
    final rows = await db.query(
      'ai_quota',
      columns: ['request_count'],
      where: 'date_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return (rows.first['request_count'] as num?)?.toInt() ?? 0;
  }

  Future<int> incrementQuotaToday() async {
    final key = _todayDateKey();
    final current = await getQuotaUsedToday();
    final updated = current + 1;

    if (kIsWeb) {
      _webQuota[key] = updated;
      return updated;
    }

    final db = await _openDb();
    await db.insert('ai_quota', {
      'date_key': key,
      'request_count': updated,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return updated;
  }

  String _todayDateKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }
}
