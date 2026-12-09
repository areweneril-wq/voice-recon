import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../domain/models.dart';
import 'common.dart';
import 'note_page.dart';

/// Teczka osoby: lista notatek, edycja danych i trwałe usunięcie.
class PersonPage extends StatelessWidget {
  const PersonPage({super.key, required this.personId});

  final String personId;

  Future<void> _edit(BuildContext context, Person person) async {
    final state = context.read<AppState>();
    final r = await showPersonDialog(context, person: person);
    if (r == null) return;
    state.updatePerson(
      person.copyWith(firstName: r.$1, lastName: r.$2, aliases: r.$3),
    );
  }

  Future<void> _delete(BuildContext context, Person person) async {
    final state = context.read<AppState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _DeleteDialog(person: person),
    );
    if (confirmed != true || !context.mounted) return;
    final n = state.deletePerson(person.id);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Usunięto ${person.fullName} i ${notesLabel(n)}.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final person = state.person(personId);
    if (person == null) {
      return const Scaffold(
        body: Center(child: Text('Ta teczka już nie istnieje.')),
      );
    }
    final notes = state.notesFor(personId);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(person.fullName),
        actions: [
          IconButton(
            tooltip: 'Edytuj',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _edit(context, person),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'delete') _delete(context, person);
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  'Usuń osobę i wszystkie notatki…',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ),
        ],
      ),
      body: notes.isEmpty
          ? const Center(child: Text('Brak notatek w tej teczce.'))
          : ListView.separated(
              padding: const EdgeInsets.all(8),
              itemCount: notes.length + (person.aliases.isEmpty ? 0 : 1),
              separatorBuilder: (_, _) => const SizedBox(height: 4),
              itemBuilder: (context, i) {
                if (person.aliases.isNotEmpty) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      child: Text(
                        'Inne formy: ${person.aliases.join(', ')}',
                        style: theme.textTheme.bodySmall,
                      ),
                    );
                  }
                  i--;
                }
                final n = notes[i];
                return Card(
                  child: ListTile(
                    title: Text(
                      n.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(formatDate(n.createdAt)),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            NotePage(noteId: n.id, personId: personId),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.person});
  final Person person;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(Icons.delete_forever, color: scheme.error),
      title: Text('Usunąć ${widget.person.fullName}?'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Zostaną trwale usunięte dane osoby i ${notesLabel(widget.person.noteCount)}. '
              'Baza zostanie przebudowana tak, by nie pozostał po nich ślad. '
              'Tej operacji nie można cofnąć.',
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _understood,
              onChanged: (v) => setState(() => _understood = v ?? false),
              title: const Text('Rozumiem, usuń bezpowrotnie'),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Anuluj'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: _understood ? () => Navigator.pop(context, true) : null,
          child: const Text('Usuń'),
        ),
      ],
    );
  }
}
