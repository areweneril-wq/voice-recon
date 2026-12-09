/// Osoba w katalogu (teczka).
class Person {
  const Person({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.aliases = const [],
    required this.createdAt,
    this.noteCount = 0,
  });

  final String id;
  final String firstName;
  final String lastName;

  /// Dodatkowe formy, którymi użytkownik nazywa tę osobę (np. "Kasia").
  final List<String> aliases;
  final DateTime createdAt;
  final int noteCount;

  String get fullName => '$firstName $lastName'.trim();

  Person copyWith({
    String? firstName,
    String? lastName,
    List<String>? aliases,
  }) => Person(
    id: id,
    firstName: firstName ?? this.firstName,
    lastName: lastName ?? this.lastName,
    aliases: aliases ?? this.aliases,
    createdAt: createdAt,
    noteCount: noteCount,
  );
}

/// Notatka: transkrypcja nagrania lub tekst wpisany ręcznie.
class Note {
  const Note({
    required this.id,
    required this.personId,
    required this.text,
    required this.createdAt,
    this.durationMs,
  });

  final String id;

  /// `null` oznacza notatkę jeszcze nieprzypisaną do żadnej teczki.
  final String? personId;
  final String text;
  final DateTime createdAt;

  /// Długość nagrania, jeśli notatka powstała z dyktowania.
  final int? durationMs;

  Note copyWith({String? text, String? personId, bool clearPerson = false}) =>
      Note(
        id: id,
        personId: clearPerson ? null : (personId ?? this.personId),
        text: text ?? this.text,
        createdAt: createdAt,
        durationMs: durationMs,
      );
}
