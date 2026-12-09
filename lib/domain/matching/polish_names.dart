/// Uproszczona, regułowa obsługa odmiany polskich imion i nazwisk.
///
/// Nie jest to pełny lematyzator (taki jak Morfeusz), tylko zestaw reguł
/// wystarczający do porównania form w tekście ("Kowalskiego", "Annie")
/// z formą w katalogu ("Kowalski", "Anna"). Każda propozycja i tak trafia
/// do użytkownika do potwierdzenia.
library;

const _letters = 'A-Za-zĄĆĘŁŃÓŚŹŻąćęłńóśźż';

/// Słowo z pozycją w tekście.
class Token {
  const Token(this.text, this.start, {required this.sentenceStart});

  final String text;
  final int start;

  /// Czy słowo otwiera zdanie (wielka litera nic wtedy nie znaczy).
  final bool sentenceStart;

  bool get isCapitalized {
    final first = text[0];
    return first != first.toLowerCase() && first == first.toUpperCase();
  }

  String get lower => text.toLowerCase();
}

final _tokenRe = RegExp('[$_letters]+(?:-[$_letters]+)*');
final _sentenceEndRe = RegExp(r'[.!?…]\s*$');

List<Token> tokenize(String text) {
  final tokens = <Token>[];
  var lastEnd = 0;
  for (final m in _tokenRe.allMatches(text)) {
    final between = text.substring(lastEnd, m.start);
    final sentenceStart =
        tokens.isEmpty ||
        _sentenceEndRe.hasMatch(between) ||
        between.contains('\n');
    tokens.add(Token(m.group(0)!, m.start, sentenceStart: sentenceStart));
    lastEnd = m.end;
  }
  return tokens;
}

/// Końcówki fleksyjne, od najdłuższych. Usuwamy co najwyżej jedną.
const _endings = [
  'iego',
  'iemu',
  'owie',
  'ami',
  'ach',
  'owi',
  'iej',
  'iem',
  'ego',
  'emu',
  'ich',
  'imi',
  'ym',
  'im',
  'ej',
  'em',
  'om',
  'ie',
  'ą',
  'ę',
  'a',
  'y',
  'i',
  'u',
  'e',
  'o',
];

/// Rdzeń słowa: forma bez końcówki. "Kowalskiego" → "kowalsk",
/// "Kowalska" → "kowalsk", "Annie" → "ann", "Piotrem" → "piotr".
String stem(String word) {
  final w = word.toLowerCase();
  for (final e in _endings) {
    if (w.endsWith(e) && w.length - e.length >= 2) {
      return w.substring(0, w.length - e.length);
    }
  }
  return w;
}

/// Wszystkie rdzenie, pod którymi słowo może wystąpić. Uwzględnia
/// e ruchome ("Marek" / "Marka") i oboczności ("Agnieszka" / "Agnieszce").
Set<String> stemVariants(String word) {
  final s = stem(word);
  final out = <String>{s};
  // e ruchome: marek → mark, jacek → jack, paweł → pawł, leszek → leszk
  final fleeting = RegExp(r'e([kcł])$');
  if (fleeting.hasMatch(s) && s.length >= 4) {
    out.add(s.replaceFirstMapped(fleeting, (m) => m.group(1)!));
  }
  // oboczności w celowniku/miejscowniku: agnieszc(e) → agnieszk, oldz(e) → olg,
  // piotrz(e) → piotr
  if (s.endsWith('c')) out.add('${s.substring(0, s.length - 1)}k');
  if (s.endsWith('dz')) out.add('${s.substring(0, s.length - 2)}g');
  if (s.endsWith('rz')) out.add(s.substring(0, s.length - 1));
  return out;
}

/// Nazwy z wielkiej litery, które nie są imionami ani nazwiskami.
const nonNameWords = {
  'pan',
  'pani',
  'pana',
  'panu',
  'panem',
  'panią',
  'panie',
  'państwo',
  'poniedziałek',
  'wtorek',
  'środa',
  'czwartek',
  'piątek',
  'sobota',
  'niedziela',
  'styczeń',
  'luty',
  'marzec',
  'kwiecień',
  'maj',
  'czerwiec',
  'lipiec',
  'sierpień',
  'wrzesień',
  'październik',
  'listopad',
  'grudzień',
  'polska',
  'polski',
  'warszawa',
  'kraków',
  'dzisiaj',
  'dziś',
  'jutro',
  'wczoraj',
  'spotkanie',
  'notatka',
  'rozmowa',
  'telefon',
  'umowa',
  'sprawa',
  'ja',
  'my',
  'on',
  'ona',
  'oni',
  'to',
  'ten',
  'ta',
  'tak',
  'nie',
  'w',
  'z',
  'i',
  'a',
  'o',
  'na',
  'do',
  'od',
  'po',
  'za',
  'ze',
  'we',
  'że',
  'ale',
};

/// Męskie imiona zakończone na -i/-y w mianowniku.
const _maleNamesEndingIY = {'antoni', 'jerzy', 'ignacy'};

/// Imiona z e ruchomym: rdzeń bez "e" → mianownik.
const _fleetingFirstNames = {
  'mark': 'Marek',
  'jack': 'Jacek',
  'wojtk': 'Wojtek',
  'leszk': 'Leszek',
  'frank': 'Franek',
  'pawł': 'Paweł',
  'józk': 'Józek',
  'stefk': 'Stefek',
  'bolk': 'Bolek',
  'zbyszk': 'Zbyszek',
};

String _cap(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).toLowerCase();

String _capParts(String s) => s.split('-').map(_cap).join('-');

bool _isAdjectivalFemale(String l) =>
    RegExp(r'(sk|ck|dzk)(a|iej|ą)$').hasMatch(l);
bool _isAdjectivalMaleOblique(String l) =>
    RegExp(r'(sk|ck|dzk)(iego|iemu|im)$').hasMatch(l);

/// Najlepsze przypuszczenie mianownika dla pary "imię nazwisko" z tekstu,
/// np. "Janem Kowalskim" → ("Jan", "Kowalski"),
/// "Anną Nowak" → ("Anna", "Nowak"), "Agnieszce Wiśniewskiej" →
/// ("Agnieszka", "Wiśniewska"). Wynik użytkownik może poprawić.
(String, String) guessNominative(String first, String last) {
  final f = first.toLowerCase();
  final l = last.toLowerCase();

  final bool female;
  if (_isAdjectivalFemale(l)) {
    female = true;
  } else if (_isAdjectivalMaleOblique(l) ||
      RegExp(r'(ski|cki|dzki)$').hasMatch(l)) {
    female = false;
  } else if (RegExp(r'(ą|ę)$').hasMatch(f) ||
      (RegExp(r'[yi]$').hasMatch(f) && !_maleNamesEndingIY.contains(f))) {
    female = true;
  } else if (f.endsWith('a')) {
    // "Jana Nowaka" (dopełniacz męski) vs "Anna Nowak" (mianownik żeński):
    // nazwisko rzeczownikowe kobiety się nie odmienia.
    female = !(l.endsWith('a') && !_isAdjectivalFemale(l));
  } else {
    female =
        RegExp(r'(ie|ce|dze)$').hasMatch(f) &&
        !l.endsWith('u') &&
        !RegExp(r'(em|owi|ie)$').hasMatch(l);
  }

  return (
    _capParts(_firstNominative(f, female)),
    _capParts(_lastNominative(l, female)),
  );
}

String _firstNominative(String f, bool female) {
  if (female) {
    if (RegExp(r'(ą|ę|y|i)$').hasMatch(f) && !f.endsWith('ii')) {
      final base = f.substring(0, f.length - 1);
      // Agnieszki → Agnieszka, Olgi → Olga
      return '${base}a';
    }
    if (f.endsWith('ii')) {
      return '${f.substring(0, f.length - 2)}ia'; // Marii → Maria
    }
    if (f.endsWith('ce')) {
      return '${f.substring(0, f.length - 2)}ka'; // Agnieszce
    }
    if (f.endsWith('dze')) return '${f.substring(0, f.length - 3)}ga'; // Oldze
    if (f.endsWith('ie')) return '${f.substring(0, f.length - 2)}a'; // Annie
    return f;
  }
  if (_maleNamesEndingIY.contains(f)) return f;
  String base = f;
  for (final e in ['owi', 'iem', 'em', 'rze', 'ie', 'a', 'u']) {
    if (f.endsWith(e) && f.length - e.length >= 2) {
      base = f.substring(0, f.length - e.length);
      if (e == 'rze') base = '${base}r';
      break;
    }
  }
  return _fleetingFirstNames[base]?.toLowerCase() ?? base;
}

String _lastNominative(String l, bool female) {
  final adj = RegExp(r'(sk|ck|dzk)(iego|iemu|im|iej|ą|a|i)$').firstMatch(l);
  if (adj != null) {
    final base = l.substring(0, adj.start) + adj.group(1)!;
    return female ? '${base}a' : '${base}i';
  }
  if (female) return l; // "Nowak" się nie odmienia dla kobiety
  for (final e in ['owi', 'iem', 'em', 'ie', 'a', 'u']) {
    if (l.endsWith(e) && l.length - e.length >= 3) {
      return l.substring(0, l.length - e.length);
    }
  }
  return l;
}
