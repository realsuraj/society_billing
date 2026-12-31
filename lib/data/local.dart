import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/society.dart';
import '../domain/operations.dart';
import 'demo.dart';

export 'demo.dart' show cedar;

class LocalRepository implements SocietyRepository {
  final Database db;
  LocalRepository(this.db);
  static Future<LocalRepository> open(
    DatabaseFactory factory, [
    String path = 'society_desk.db',
  ]) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE societies(id TEXT PRIMARY KEY, name TEXT UNIQUE COLLATE NOCASE, payload TEXT NOT NULL)',
          );
          for (final s in demoSocieties()) {
            await db.insert('societies', row(s));
          }
        },
      ),
    );
    return LocalRepository(db);
  }

  static Map<String, String> row(Society s) => {
    'id': s.id,
    'name': s.name,
    'payload': jsonEncode(s),
  };
  Society decode(Map<String, Object?> row) =>
      Society.read(jsonDecode(row['payload'] as String));
  @override
  Future<List<Society>> all() async =>
      (await db.query('societies', orderBy: 'rowid')).map(decode).toList();
  @override
  Future<Society> create(Fields profile, int year) async {
    require(
      (profile['Name'] ?? '').trim().isNotEmpty &&
          (profile['City'] ?? '').trim().isNotEmpty &&
          year >= 1900 &&
          year <= 2200,
      'Enter name, city and a valid starting year',
    );
    final s = Society.create(DateTime.now().microsecondsSinceEpoch.toString(), {
      'Name': profile['Name']!.trim(),
      ...profile.map((k, v) => MapEntry(k, v.trim())),
    }, year);
    try {
      await db.insert('societies', row(s));
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw StateError('Society name already exists');
      }
      rethrow;
    }
    return s;
  }

  @override
  Future<Society> execute(String id, int revision, int year, Command command) =>
      db.transaction((tx) async {
        final s = decode(
          (await tx.query('societies', where: 'id=?', whereArgs: [id])).single,
        );
        if (s.replay(year, command)) return s;
        require(
          s.revision == revision,
          'Changes detected. Reopen this society.',
        );
        s.apply(year, command);
        await tx.update('societies', row(s), where: 'id=?', whereArgs: [id]);
        return s;
      });
}
