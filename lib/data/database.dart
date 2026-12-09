import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

import '../domain/models.dart';

/// Rzucany, gdy aplikacja dostałaby nieszyfrowane SQLite zamiast
/// SQLite3MultipleCiphers. Wtedy wolimy nie uruchomić się wcale.
class EncryptionUnavailableException implements Exception {
  @override
  String toString() =>
      'Biblioteka SQLite nie obsługuje szyfrowania – baza nie zostanie otwarta.';
}

/// Lokalna, szyfrowana baza notatek i osób.
///
/// Plik bazy jest w całości zaszyfrowany (SQLite3MultipleCiphers,
/// domyślnie ChaCha20-Poly1305). Klucz przechowuje Pęk kluczy systemu
/// (patrz `KeyStore`). Włączone `secure_delete` nadpisuje zerami usunięte
/// rekordy, a po usunięciu osoby wykonujemy `VACUUM`.
class AppDatabase {
  AppDatabase._(this._db);

  final Database _db;
  static const _uuid = Uuid();
  static const schemaVersion = 1;

  /// Otwiera (lub tworzy) zaszyfrowaną bazę w pliku [path].
  static AppDatabase open(String path, {required String key}) {
    final db = sqlite3.open(path);
    try {
      if (db.select('PRAGMA cipher').isEmpty) {
        throw EncryptionUnavailableException();
      }
      db.execute("PRAGMA key = '${key.replaceAll("'", "''")}'");
      // Wymusza odczyt – zły klucz kończy się tu błędem SQLITE_NOTADB.
      db.select('SELECT count(*) FROM sqlite_master');
      db.execute('PRAGMA foreign_keys = ON');
      db.execute('PRAGMA secure_delete = ON');
      _migrate(db);
      return AppDatabase._(db);
    } catch (_) {
      db.close();
      rethrow;
    }
  }

  static void _migrate(Database db) {
    final version = db.select('PRAGMA user_version').first.columnAt(0) as int;
    if (version < 1) {
      db.execute('''
        CREATE TABLE persons (
          id TEXT PRIMARY KEY,
          first_name TEXT NOT NULL,
          last_name TEXT NOT NULL,
          aliases TEXT NOT NULL DEFAULT '',
          created_at INTEGER NOT NULL
        );
        CREATE TABLE notes (
          id TEXT PRIMARY KEY,
          person_id TEXT REFERENCES persons(id) ON DELETE CASCADE,
          text TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          duration_ms INTEGER
        );
        CREATE INDEX notes_person ON notes(person_id, created_at);
        CREATE TABLE settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        );
      ''');
    }
    db.execute('PRAGMA user_version = $schemaVersion');
  }

  void close() => _db.close();

  // --- Osoby ---------------------------------------------------------------

  List<Person> people() {
    final rows = _db.select('''
      SELECT p.*, (SELECT count(*) FROM notes n WHERE n.person_id = p.id) AS note_count
      FROM persons p
      ORDER BY p.last_name COLLATE NOCASE, p.first_name COLLATE NOCASE
    ''');
    return rows.map(_personFromRow).toList();
  }

  Person? person(String id) {
    final rows = _db.select(
      '''
      SELECT p.*, (SELECT count(*) FROM notes n WHERE n.person_id = p.id) AS note_count
      FROM persons p WHERE p.id = ?
    ''',
      [id],
    );
    return rows.isEmpty ? null : _personFromRow(rows.first);
  }

  Person addPerson(
    String firstName,
    String lastName, {
    List<String> aliases = const [],
  }) {
    final person = Person(
      id: _uuid.v4(),
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      aliases: aliases,
      createdAt: DateTime.now(),
    );
    _db.execute(
      'INSERT INTO persons (id, first_name, last_name, aliases, created_at) VALUES (?, ?, ?, ?, ?)',
      [
        person.id,
        person.firstName,
        person.lastName,
        _encodeAliases(person.aliases),
        person.createdAt.millisecondsSinceEpoch,
      ],
    );
    return person;
  }

  void updatePerson(Person person) {
    _db.execute(
      'UPDATE persons SET first_name = ?, last_name = ?, aliases = ? WHERE id = ?',
      [
        person.firstName.trim(),
        person.lastName.trim(),
        _encodeAliases(person.aliases),
        person.id,
      ],
    );
  }

  /// Trwale usuwa osobę wraz ze wszystkimi jej notatkami (prawo do usunięcia
  /// danych, art. 17 RODO). Zwraca liczbę usuniętych notatek.
  int deletePersonWithNotes(String personId) {
    late int deleted;
    _transaction(() {
      _db.execute('DELETE FROM notes WHERE person_id = ?', [personId]);
      deleted = _db.updatedRows;
      _db.execute('DELETE FROM persons WHERE id = ?', [personId]);
    });
    // Odbudowuje plik bez wolnych stron, żeby po danych nie został ślad.
    _db.execute('VACUUM');
    return deleted;
  }

  // --- Notatki -------------------------------------------------------------

  List<Note> notesFor(String personId) => _db
      .select(
        'SELECT * FROM notes WHERE person_id = ? ORDER BY created_at DESC',
        [personId],
      )
      .map(_noteFromRow)
      .toList();

  List<Note> unassignedNotes() => _db
      .select(
        'SELECT * FROM notes WHERE person_id IS NULL ORDER BY created_at DESC',
      )
      .map(_noteFromRow)
      .toList();

  Note addNote(String text, {String? personId, int? durationMs}) {
    final note = Note(
      id: _uuid.v4(),
      personId: personId,
      text: text,
      createdAt: DateTime.now(),
      durationMs: durationMs,
    );
    _db.execute(
      'INSERT INTO notes (id, person_id, text, created_at, duration_ms) VALUES (?, ?, ?, ?, ?)',
      [
        note.id,
        note.personId,
        note.text,
        note.createdAt.millisecondsSinceEpoch,
        note.durationMs,
      ],
    );
    return note;
  }

  void updateNote(Note note) {
    _db.execute('UPDATE notes SET text = ?, person_id = ? WHERE id = ?', [
      note.text,
      note.personId,
      note.id,
    ]);
  }

  void deleteNote(String id) =>
      _db.execute('DELETE FROM notes WHERE id = ?', [id]);

  // --- Ustawienia ----------------------------------------------------------

  String? setting(String key) {
    final rows = _db.select('SELECT value FROM settings WHERE key = ?', [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  void setSetting(String key, String value) => _db.execute(
    'INSERT INTO settings (key, value) VALUES (?, ?) '
    'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
    [key, value],
  );

  // --- Pomocnicze ----------------------------------------------------------

  void _transaction(void Function() body) {
    _db.execute('BEGIN');
    try {
      body();
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  static String _encodeAliases(List<String> aliases) =>
      aliases.map((a) => a.trim()).where((a) => a.isNotEmpty).join('\n');

  static Person _personFromRow(Row r) => Person(
    id: r['id'] as String,
    firstName: r['first_name'] as String,
    lastName: r['last_name'] as String,
    aliases: (r['aliases'] as String)
        .split('\n')
        .where((a) => a.isNotEmpty)
        .toList(),
    createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
    noteCount: (r['note_count'] as int?) ?? 0,
  );

  static Note _noteFromRow(Row r) => Note(
    id: r['id'] as String,
    personId: r['person_id'] as String?,
    text: r['text'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
    durationMs: r['duration_ms'] as int?,
  );
}
