import 'package:flutter_test/flutter_test.dart';
import 'package:voice_recon/domain/matching/person_matcher.dart';
import 'package:voice_recon/domain/models.dart';

Person p(
  String id,
  String first,
  String last, {
  List<String> aliases = const [],
}) => Person(
  id: id,
  firstName: first,
  lastName: last,
  aliases: aliases,
  createdAt: DateTime(2026),
);

void main() {
  const matcher = PersonMatcher();
  final people = [
    p('1', 'Jan', 'Kowalski'),
    p('2', 'Anna', 'Nowak'),
    p('3', 'Katarzyna', 'Wiśniewska', aliases: ['Kasia']),
    p('4', 'Marek', 'Zieliński'),
  ];

  test('dopasowuje pełne imię i nazwisko w odmianie', () {
    final r = matcher.match(
      'Spotkałem się dziś z Janem Kowalskim w sprawie umowy.',
      people,
    );
    expect(r.best?.person.id, '1');
    expect(r.best!.score, greaterThanOrEqualTo(0.9));
    expect(r.best!.evidence, contains('Janem Kowalskim'));
  });

  test('dopasowuje samo nazwisko w dopełniaczu', () {
    final r = matcher.match(
      'Brak odpowiedzi od pani Nowak, trzeba zadzwonić.',
      people,
    );
    expect(r.best?.person.id, '2');
    expect(r.best!.score, greaterThanOrEqualTo(0.7));
  });

  test('dopasowuje żeńskie nazwisko przymiotnikowe i zdrobnienie', () {
    final r1 = matcher.match(
      'Rozmowa z Katarzyną Wiśniewską o terminie.',
      people,
    );
    expect(r1.best?.person.id, '3');
    final r2 = matcher.match('Kasia prosi o przesłanie dokumentów.', people);
    expect(r2.best?.person.id, '3');
  });

  test('toleruje drobny błąd transkrypcji w nazwisku', () {
    final r = matcher.match('Marek Zielińki zgłosił problem.', people);
    expect(r.best?.person.id, '4');
  });

  test('rankuje osobę z pełnym imieniem i nazwiskiem wyżej niż samo imię', () {
    final r = matcher.match(
      'Anna mówiła, że Jan Kowalski przyjdzie jutro.',
      people,
    );
    expect(r.matches.map((m) => m.person.id).take(2), ['1', '2']);
  });

  test('proponuje nową teczkę dla nieznanej osoby w mianowniku', () {
    final r = matcher.match(
      'Spotkanie z Tomaszem Lewandowskim w sprawie najmu.',
      people,
    );
    expect(r.matches, isEmpty);
    expect(r.newPeople.single.firstName, 'Tomasz');
    expect(r.newPeople.single.lastName, 'Lewandowski');
    expect(r.newPeople.single.mention, 'Tomaszem Lewandowskim');
  });

  test('nie traktuje słowa otwierającego zdanie jako imienia', () {
    final r = matcher.match('Zadzwoniła Agnieszka Wójcik z pytaniem.', people);
    expect(r.newPeople.map((s) => '${s.firstName} ${s.lastName}'), [
      'Agnieszka Wójcik',
    ]);
  });

  test('nie proponuje nowej osoby dla już dopasowanej', () {
    final r = matcher.match('Jan Kowalski dzwonił.', people);
    expect(r.newPeople, isEmpty);
  });

  test('zwykły tekst bez osób nie daje propozycji', () {
    final r = matcher.match(
      'trzeba kupić papier do drukarki i zapłacić rachunek',
      people,
    );
    expect(r.matches, isEmpty);
    expect(r.newPeople, isEmpty);
  });
}
