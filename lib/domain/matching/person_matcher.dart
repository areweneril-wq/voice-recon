import 'dart:math' as math;

import '../models.dart';
import 'polish_names.dart';
import 'similarity.dart';

/// Propozycja przypisania notatki do istniejącej osoby.
class PersonMatch {
  const PersonMatch(this.person, this.score, this.evidence);

  final Person person;

  /// Pewność 0..1.
  final double score;

  /// Fragmenty tekstu, na podstawie których powstała propozycja.
  final List<String> evidence;
}

/// Propozycja założenia nowej teczki dla osoby wspomnianej w tekście.
class NewPersonSuggestion {
  const NewPersonSuggestion(this.firstName, this.lastName, this.mention);

  final String firstName;
  final String lastName;

  /// Forma, w jakiej osoba pojawiła się w tekście, np. "Janem Kowalskim".
  final String mention;
}

class MatchResult {
  const MatchResult(this.matches, this.newPeople);

  final List<PersonMatch> matches;
  final List<NewPersonSuggestion> newPeople;

  PersonMatch? get best => matches.isEmpty ? null : matches.first;
}

/// Dopasowuje treść notatki do osób z katalogu.
///
/// Działa w pełni lokalnie: tokenizacja, regułowe sprowadzanie polskich
/// odmian do rdzenia i porównanie rozmyte (Jaro-Winkler), z premią za
/// imię i nazwisko stojące obok siebie. Gdy nikt z katalogu nie pasuje,
/// wyszukuje pary "Imię Nazwisko" i proponuje nową teczkę.
class PersonMatcher {
  const PersonMatcher({this.minScore = 0.35, this.fuzzyThreshold = 0.92});

  final double minScore;
  final double fuzzyThreshold;

  MatchResult match(String text, List<Person> people) {
    final tokens = tokenize(text);
    final tokenStems = [for (final t in tokens) stemVariants(t.text)];
    final usedTokens = <int>{};

    final matches = <PersonMatch>[];
    for (final person in people) {
      final m = _scorePerson(person, tokens, tokenStems, usedTokens);
      if (m != null && m.score >= minScore) matches.add(m);
    }
    matches.sort((a, b) => b.score.compareTo(a.score));

    final newPeople = _findNewPeople(tokens, usedTokens, people);
    return MatchResult(matches, newPeople);
  }

  bool _matches(Set<String> tokenVariants, Set<String> nameVariants) {
    for (final t in tokenVariants) {
      for (final n in nameVariants) {
        if (t == n) return true;
        // Krótkie rdzenie tylko dokładnie, żeby "ew" nie łapało przypadkiem.
        if (t.length >= 5 &&
            n.length >= 5 &&
            jaroWinkler(t, n) >= fuzzyThreshold) {
          return true;
        }
      }
    }
    return false;
  }

  PersonMatch? _scorePerson(
    Person person,
    List<Token> tokens,
    List<Set<String>> tokenStems,
    Set<int> usedTokens,
  ) {
    final firstParts = person.firstName
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty);
    final lastParts = person.lastName
        .split(RegExp(r'[\s-]+'))
        .where((s) => s.isNotEmpty);
    final firstVariants = {for (final p in firstParts) ...stemVariants(p)};
    final lastVariants = {for (final p in lastParts) ...stemVariants(p)};
    final aliasVariants = {for (final a in person.aliases) ...stemVariants(a)};

    final isFirst = <int>{};
    final isLast = <int>{};
    for (var i = 0; i < tokens.length; i++) {
      if (nonNameWords.contains(tokens[i].lower)) continue;
      final shortStem = tokenStems[i].every((s) => s.length < 4);
      // Krótkie słowo pisane małą literą to raczej zwykły wyraz niż imię.
      if (shortStem && !tokens[i].isCapitalized) continue;
      if (lastVariants.isNotEmpty && _matches(tokenStems[i], lastVariants)) {
        isLast.add(i);
      } else if ((firstVariants.isNotEmpty &&
              _matches(tokenStems[i], firstVariants)) ||
          (aliasVariants.isNotEmpty &&
              _matches(tokenStems[i], aliasVariants))) {
        isFirst.add(i);
      }
    }
    if (isFirst.isEmpty && isLast.isEmpty) return null;

    final evidence = <String>[];
    var best = 0.0;
    var mentions = 0;
    final consumed = <int>{};

    double weight(int i) => tokens[i].isCapitalized ? 1.0 : 0.8;

    for (final i in isLast) {
      final neighbours = [i - 1, i + 1].where(isFirst.contains);
      if (neighbours.isNotEmpty) {
        final j = neighbours.first;
        best = math.max(best, 1.0 * weight(i));
        final a = math.min(i, j), b = math.max(i, j);
        evidence.add('${tokens[a].text} ${tokens[b].text}');
        consumed.addAll([i, j]);
      } else {
        best = math.max(best, 0.75 * weight(i));
        evidence.add(tokens[i].text);
        consumed.add(i);
      }
      mentions++;
    }
    for (final i in isFirst.difference(consumed)) {
      best = math.max(best, 0.45 * weight(i));
      evidence.add(tokens[i].text);
      consumed.add(i);
      mentions++;
    }
    usedTokens.addAll(consumed);

    final score = math.min(1.0, best + 0.05 * math.min(2, mentions - 1));
    return PersonMatch(person, score, evidence.toSet().toList());
  }

  List<NewPersonSuggestion> _findNewPeople(
    List<Token> tokens,
    Set<int> usedTokens,
    List<Person> people,
  ) {
    bool candidate(int i) =>
        i < tokens.length &&
        !usedTokens.contains(i) &&
        tokens[i].isCapitalized &&
        tokens[i].text.length >= 2 &&
        !nonNameWords.contains(tokens[i].lower);

    final known = {for (final p in people) p.fullName.toLowerCase()};
    final seen = <String>{};
    final out = <NewPersonSuggestion>[];
    for (var i = 0; i + 1 < tokens.length; i++) {
      if (!candidate(i) || !candidate(i + 1)) continue;
      // Drugie słowo nie może zaczynać nowego zdania.
      if (tokens[i + 1].sentenceStart) continue;
      // "Spotkałem Jana Kowalskiego": słowo otwierające zdanie przed parą
      // innych słów z wielkiej litery to zwykle nie imię.
      if (tokens[i].sentenceStart &&
          candidate(i + 2) &&
          !tokens[i + 2].sentenceStart) {
        continue;
      }
      final (first, last) = guessNominative(tokens[i].text, tokens[i + 1].text);
      final key = '$first $last'.toLowerCase();
      if (known.contains(key) || !seen.add(key)) continue;
      out.add(
        NewPersonSuggestion(
          first,
          last,
          '${tokens[i].text} ${tokens[i + 1].text}',
        ),
      );
      i++;
    }
    return out;
  }
}
