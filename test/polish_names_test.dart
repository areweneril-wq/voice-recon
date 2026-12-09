import 'package:flutter_test/flutter_test.dart';
import 'package:voice_recon/domain/matching/polish_names.dart';

void main() {
  group('stem', () {
    test('sprowadza odmiany nazwisk przymiotnikowych do jednego rdzenia', () {
      for (final w in [
        'Kowalski',
        'Kowalskiego',
        'Kowalskiemu',
        'Kowalskim',
        'Kowalska',
        'Kowalskiej',
        'Kowalską',
      ]) {
        expect(stem(w), 'kowalsk', reason: w);
      }
    });

    test('sprowadza odmiany imion i nazwisk rzeczownikowych', () {
      expect(
        {
          for (final w in ['Nowak', 'Nowaka', 'Nowakowi', 'Nowakiem']) stem(w),
        },
        {'nowak'},
      );
      expect(
        {
          for (final w in ['Anna', 'Anny', 'Annie', 'Annę', 'Anną']) stem(w),
        },
        {'ann'},
      );
      expect(
        {
          for (final w in ['Piotr', 'Piotra', 'Piotrowi', 'Piotrem']) stem(w),
        },
        {'piotr'},
      );
      expect(
        {
          for (final w in ['Ewa', 'Ewy', 'Ewie', 'Ewę', 'Ewą']) stem(w),
        },
        {'ew'},
      );
    });
  });

  group('stemVariants', () {
    test('obsługuje e ruchome i oboczności', () {
      expect(
        stemVariants('Marek').intersection(stemVariants('Markiem')),
        isNotEmpty,
      );
      expect(
        stemVariants('Paweł').intersection(stemVariants('Pawła')),
        isNotEmpty,
      );
      expect(
        stemVariants('Agnieszka').intersection(stemVariants('Agnieszce')),
        isNotEmpty,
      );
      expect(
        stemVariants('Piotr').intersection(stemVariants('Piotrze')),
        isNotEmpty,
      );
    });
  });

  group('tokenize', () {
    test('oznacza początki zdań', () {
      final t = tokenize('Dzisiaj rano. Spotkanie z Janem');
      expect(t.map((e) => e.sentenceStart).toList(), [
        true,
        false,
        true,
        false,
        false,
      ]);
    });
  });

  group('guessNominative', () {
    final cases = {
      ('Janem', 'Kowalskim'): ('Jan', 'Kowalski'),
      ('Jana', 'Kowalskiego'): ('Jan', 'Kowalski'),
      ('Jana', 'Nowaka'): ('Jan', 'Nowak'),
      ('Markiem', 'Nowakiem'): ('Marek', 'Nowak'),
      ('Piotrowi', 'Wiśniewskiemu'): ('Piotr', 'Wiśniewski'),
      ('Anną', 'Nowak'): ('Anna', 'Nowak'),
      ('Anny', 'Kowalskiej'): ('Anna', 'Kowalska'),
      ('Annie', 'Nowak'): ('Anna', 'Nowak'),
      ('Agnieszce', 'Wiśniewskiej'): ('Agnieszka', 'Wiśniewska'),
      ('Katarzynę', 'Zielińską'): ('Katarzyna', 'Zielińska'),
      ('Pawłem', 'Lewandowskim'): ('Paweł', 'Lewandowski'),
      ('Jan', 'Kowalski'): ('Jan', 'Kowalski'),
      ('Anna', 'Nowak'): ('Anna', 'Nowak'),
      ('Marii', 'Kaczmarek'): ('Maria', 'Kaczmarek'),
    };
    cases.forEach((input, expected) {
      test('${input.$1} ${input.$2} → ${expected.$1} ${expected.$2}', () {
        expect(guessNominative(input.$1, input.$2), expected);
      });
    });
  });
}
