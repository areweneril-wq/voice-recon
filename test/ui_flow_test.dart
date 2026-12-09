import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:voice_recon/app_state.dart';
import 'package:voice_recon/data/database.dart';
import 'package:voice_recon/services/transcriber.dart';
import 'package:voice_recon/ui/assign_page.dart';
import 'package:voice_recon/ui/home_page.dart';

void main() {
  late AppState state;
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('voice_recon_ui');
    state = AppState(
      AppDatabase.open('${dir.path}/t.db', key: 'test'),
      Transcriber(),
    );
  });
  tearDown(() {
    state.db.close();
    dir.deleteSync(recursive: true);
  });

  Widget wrap(Widget child) => ChangeNotifierProvider.value(
    value: state,
    child: MaterialApp(home: child),
  );

  testWidgets('ekran przypisania proponuje osobę z katalogu i zwraca wybór', (
    tester,
  ) async {
    final jan = state.addPerson('Jan', 'Kowalski');
    state.addPerson('Anna', 'Nowak');
    Assignment? result;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.push<Assignment>(
                context,
                MaterialPageRoute(
                  builder: (_) => const AssignPage(
                    text: 'Rozmowa z Janem Kowalskim o umowie.',
                  ),
                ),
              );
            },
            child: const Text('start'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('start'));
    await tester.pumpAndSettle();

    expect(find.text('Proponowane osoby z katalogu'), findsOneWidget);
    expect(find.text('Jan Kowalski'), findsOneWidget);
    expect(find.text('Anna Nowak'), findsNothing);

    await tester.tap(find.text('Potwierdź'));
    await tester.pumpAndSettle();
    expect(result, isA<AssignToPerson>());
    expect((result! as AssignToPerson).personId, jan.id);
  });

  testWidgets('ekran przypisania proponuje nową teczkę w mianowniku', (
    tester,
  ) async {
    Assignment? result;
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.push<Assignment>(
                context,
                MaterialPageRoute(
                  builder: (_) => const AssignPage(
                    text: 'Telefon od Agnieszki Wiśniewskiej.',
                  ),
                ),
              );
            },
            child: const Text('start'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('start'));
    await tester.pumpAndSettle();

    expect(find.text('Agnieszka Wiśniewska'), findsOneWidget);
    await tester.tap(find.text('Potwierdź'));
    await tester.pumpAndSettle();
    final a = result! as AssignToNewPerson;
    expect((a.firstName, a.lastName), ('Agnieszka', 'Wiśniewska'));

    state.saveNote('Telefon od Agnieszki Wiśniewskiej.', a);
    expect(state.people.single.fullName, 'Agnieszka Wiśniewska');
    expect(state.people.single.noteCount, 1);
  });

  testWidgets('usunięcie osoby z teczki wymaga potwierdzenia i usuwa notatki', (
    tester,
  ) async {
    final jan = state.addPerson('Jan', 'Kowalski');
    state.saveNote('notatka 1', AssignToPerson(jan.id));
    state.saveNote('notatka 2', AssignToPerson(jan.id));

    await tester.pumpWidget(wrap(const HomePage()));
    expect(find.text('2 notatki'), findsOneWidget);
    await tester.tap(find.text('Jan Kowalski'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usuń osobę i wszystkie notatki…'));
    await tester.pumpAndSettle();

    // Przycisk nieaktywny, dopóki użytkownik nie potwierdzi.
    await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
    await tester.pumpAndSettle();
    expect(state.people, hasLength(1));

    await tester.tap(find.text('Rozumiem, usuń bezpowrotnie'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
    await tester.pumpAndSettle();

    expect(state.people, isEmpty);
    expect(state.notesFor(jan.id), isEmpty);
    expect(find.textContaining('Brak teczek'), findsOneWidget);
  });
}
