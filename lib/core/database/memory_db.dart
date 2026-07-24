import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import '../utils/app_constants.dart';

/// SQLite-backed persistent memory store.
/// Records learned facts (traits) about the user so the companion can
/// personalise responses over time.
class MemoryDatabase {
  MemoryDatabase._();

  static final MemoryDatabase _instance = MemoryDatabase._();
  factory MemoryDatabase() => _instance;

  Database? _database;

  Future<Database> get database async {
    _database ??= await _init();
    return _database!;
  }

  Future<Database> _init() async {
    final dbPath = await getDatabasesPath();
    final fullPath = join(dbPath, AppConstants.dbName);

    return openDatabase(
      fullPath,
      version: AppConstants.dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE user_traits (
            id       INTEGER PRIMARY KEY AUTOINCREMENT,
            trait    TEXT    NOT NULL,
            category TEXT,
            created_at TEXT
          )
        ''');
      },
    );
  }

  Future<void> insertTrait(String trait, String category) async {
    final db = await database;
    await db.insert('user_traits', {
      'trait': trait,
      'category': category,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<String>> getAllTraits() async {
    final db = await database;
    final rows = await db.query(
      'user_traits',
      columns: ['trait'],
      orderBy: 'id DESC',
      limit: 40,
    );
    return rows.map((r) => r['trait'] as String).toList();
  }

  Future<String> getFormattedMemoryForPrompt() async {
    final traits = await getAllTraits();
    if (traits.isEmpty) return '';
    final buffer = StringBuffer('Kullanıcı hakkında bilinenler:\n');
    for (final t in traits) {
      buffer.writeln('- $t');
    }
    return buffer.toString();
  }
}
