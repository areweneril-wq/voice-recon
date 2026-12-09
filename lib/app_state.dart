import 'package:material_ui/material_ui.dart';

import 'data/database.dart';
import 'domain/matching/person_matcher.dart';
import 'domain/models.dart';
import 'services/transcriber.dart';

/// Wybór użytkownika przy zapisywaniu notatki.
sealed class Assignment {
  const Assignment();
}

class AssignToPerson extends Assignment {
  const AssignToPerson(this.personId);
  final String personId;
}

class AssignToNewPerson extends Assignment {
  const AssignToNewPerson(this.firstName, this.lastName);
  final String firstName;
  final String lastName;
}

class LeaveUnassigned extends Assignment {
  const LeaveUnassigned();
}

/// Stan aplikacji: cienka warstwa nad bazą, którą obserwuje interfejs.
class AppState extends ChangeNotifier {
  AppState(this.db, this.transcriber) {
    _reload();
  }

  final AppDatabase db;
  final Transcriber transcriber;
  final PersonMatcher matcher = const PersonMatcher();

  List<Person> _people = const [];
  int _unassignedCount = 0;

  List<Person> get people => _people;
  int get unassignedCount => _unassignedCount;

  SpeechModel get speechModel => SpeechModel.byName(db.setting('speech_model'));
  set speechModel(SpeechModel m) {
    db.setSetting('speech_model', m.name);
    notifyListeners();
  }

  void _reload() {
    _people = db.people();
    _unassignedCount = db.unassignedNotes().length;
  }

  void _changed() {
    _reload();
    notifyListeners();
  }

  Person? person(String id) => db.person(id);
  List<Note> notesFor(String personId) => db.notesFor(personId);
  List<Note> unassignedNotes() => db.unassignedNotes();

  MatchResult match(String text) => matcher.match(text, _people);

  Person addPerson(
    String first,
    String last, {
    List<String> aliases = const [],
  }) {
    final p = db.addPerson(first, last, aliases: aliases);
    _changed();
    return p;
  }

  void updatePerson(Person p) {
    db.updatePerson(p);
    _changed();
  }

  int deletePerson(String id) {
    final n = db.deletePersonWithNotes(id);
    _changed();
    return n;
  }

  String? _resolve(Assignment a) => switch (a) {
    AssignToPerson(:final personId) => personId,
    AssignToNewPerson(:final firstName, :final lastName) =>
      db.addPerson(firstName, lastName).id,
    LeaveUnassigned() => null,
  };

  /// Zapisuje nową notatkę zgodnie z decyzją użytkownika. Zwraca id osoby.
  String? saveNote(String text, Assignment a, {int? durationMs}) {
    final personId = _resolve(a);
    db.addNote(text, personId: personId, durationMs: durationMs);
    _changed();
    return personId;
  }

  void updateNote(Note note) {
    db.updateNote(note);
    _changed();
  }

  void reassignNote(Note note, Assignment a) {
    final personId = _resolve(a);
    db.updateNote(
      personId == null
          ? note.copyWith(clearPerson: true)
          : note.copyWith(personId: personId),
    );
    _changed();
  }

  void deleteNote(String id) {
    db.deleteNote(id);
    _changed();
  }
}
