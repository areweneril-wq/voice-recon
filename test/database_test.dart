import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:voice_recon/data/database.dart';

void main() {
  late Directory dir;
  late String path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('voice_recon_test');
    path = '${dir.path}/test.db';
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('plik bazy jest zaszyfrowany i nie zawiera danych jawnym tekstem', () {
    final db = AppDatabase.open(path, key: 'klucz-testowy');
    db.addPerson('Jan', 'Kowalski');
    db.close();

    final bytes = File(path).readAsBytesSync();
    final header = String.fromCharCodes(bytes.take(15));
    expect(header, isNot('SQLite format 3'));
    expect(String.fromCharCodes(bytes).contains('Kowalski'), isFalse);
  });

  test('złym kluczem nie da się otworzyć bazy', () {
    AppDatabase.open(path, key: 'dobry').close();
    expect(
      () => AppDatabase.open(path, key: 'zly'),
      throwsA(isA<SqliteException>()),
    );
    expect(() => AppDatabase.open(path, key: 'dobry').close(), returnsNormally);
  });

  test('osoby, notatki i liczniki', () {
    final db = AppDatabase.open(path, key: 'k');
    final jan = db.addPerson('Jan', 'Kowalski', aliases: ['Janek']);
    db.addNote('pierwsza', personId: jan.id);
    db.addNote('druga', personId: jan.id, durationMs: 1200);
    db.addNote('bez teczki');

    expect(db.people().single.noteCount, 2);
    expect(db.people().single.aliases, ['Janek']);
    expect(db.notesFor(jan.id).map((n) => n.text), ['druga', 'pierwsza']);
    expect(db.unassignedNotes().single.text, 'bez teczki');

    final loose = db.unassignedNotes().single;
    db.updateNote(loose.copyWith(personId: jan.id));
    expect(db.unassignedNotes(), isEmpty);
    expect(db.person(jan.id)!.noteCount, 3);
    db.close();
  });

  test('usunięcie osoby usuwa wszystkie jej notatki i nic więcej', () {
    final db = AppDatabase.open(path, key: 'k');
    final jan = db.addPerson('Jan', 'Kowalski');
    final anna = db.addPerson('Anna', 'Nowak');
    db.addNote('tajne o Janie', personId: jan.id);
    db.addNote('drugie o Janie', personId: jan.id);
    db.addNote('o Annie', personId: anna.id);

    expect(db.deletePersonWithNotes(jan.id), 2);
    expect(db.person(jan.id), isNull);
    expect(db.people().map((p) => p.id), [anna.id]);
    expect(db.notesFor(jan.id), isEmpty);
    expect(db.notesFor(anna.id).single.text, 'o Annie');
    db.close();
  });

  test('ustawienia', () {
    final db = AppDatabase.open(path, key: 'k');
    expect(db.setting('model'), isNull);
    db.setSetting('model', 'small');
    db.setSetting('model', 'medium');
    expect(db.setting('model'), 'medium');
    db.close();
  });
}
