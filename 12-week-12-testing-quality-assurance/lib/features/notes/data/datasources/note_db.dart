import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Database opener for notes stored in SQLite
Future<Database> openNotesDb() async {
  final dir = await getDatabasesPath();
  return openDatabase(
    p.join(dir, 'clean_notes.db'),
    version: 2,
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE notes(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          body TEXT NOT NULL DEFAULT '',
          updated_at TEXT NOT NULL,
          dirty INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await db.execute(
        'CREATE INDEX idx_notes_updated_at ON notes(updated_at DESC)',
      );
      await db.execute('CREATE INDEX idx_notes_dirty ON notes(dirty)');
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_notes_updated_at ON notes(updated_at DESC)',
        );
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_notes_dirty ON notes(dirty)',
        );
      }
    },
  );
}
