import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';

String formatDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.day}.${two(d.month)}.${d.year}, ${two(d.hour)}:${two(d.minute)}';
}

String formatDuration(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

String notesLabel(int n) {
  if (n == 1) return '1 notatka';
  final lastTwo = n % 100;
  final last = n % 10;
  if (last >= 2 && last <= 4 && (lastTwo < 12 || lastTwo > 14)) {
    return '$n notatki';
  }
  return '$n notatek';
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.person, {super.key});
  final Person person;

  @override
  Widget build(BuildContext context) {
    final initials = [
      person.firstName,
      person.lastName,
    ].where((s) => s.isNotEmpty).map((s) => s[0].toUpperCase()).join();
    return CircleAvatar(child: Text(initials));
  }
}

/// Formularz osoby: imię, nazwisko, inne formy (np. zdrobnienia).
Future<(String, String, List<String>)?> showPersonDialog(
  BuildContext context, {
  Person? person,
  String? firstName,
  String? lastName,
}) {
  final first = TextEditingController(
    text: person?.firstName ?? firstName ?? '',
  );
  final last = TextEditingController(text: person?.lastName ?? lastName ?? '');
  final aliases = TextEditingController(text: person?.aliases.join(', ') ?? '');
  final formKey = GlobalKey<FormState>();

  return showDialog<(String, String, List<String>)>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(person == null ? 'Nowa teczka' : 'Edytuj osobę'),
      content: Form(
        key: formKey,
        child: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: first,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Imię'),
                textCapitalization: TextCapitalization.words,
              ),
              TextFormField(
                controller: last,
                decoration: const InputDecoration(labelText: 'Nazwisko'),
                textCapitalization: TextCapitalization.words,
                validator: (v) =>
                    (v ?? '').trim().isEmpty && first.text.trim().isEmpty
                    ? 'Podaj imię lub nazwisko'
                    : null,
              ),
              TextFormField(
                controller: aliases,
                decoration: const InputDecoration(
                  labelText: 'Inne formy (opcjonalnie)',
                  helperText:
                      'Np. zdrobnienia, oddzielone przecinkami: Kasia, Kaśka',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Anuluj'),
        ),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            Navigator.pop(context, (
              first.text.trim(),
              last.text.trim(),
              aliases.text
                  .split(',')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList(),
            ));
          },
          child: const Text('Zapisz'),
        ),
      ],
    ),
  );
}
