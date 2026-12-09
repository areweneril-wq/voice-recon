import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import 'common.dart';
import 'new_note_page.dart';
import 'person_page.dart';
import 'settings_page.dart';
import 'unassigned_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _query = '';

  Future<void> _addPerson() async {
    final state = context.read<AppState>();
    final r = await showPersonDialog(context);
    if (r == null) return;
    state.addPerson(r.$1, r.$2, aliases: r.$3);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final q = _query.toLowerCase();
    final people = state.people
        .where(
          (p) =>
              q.isEmpty ||
              p.fullName.toLowerCase().contains(q) ||
              p.aliases.any((a) => a.toLowerCase().contains(q)),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Teczki'),
        actions: [
          IconButton(
            tooltip: 'Dodaj osobę',
            icon: const Icon(Icons.person_add_alt_1),
            onPressed: _addPerson,
          ),
          IconButton(
            tooltip: 'Ustawienia',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.mic),
        label: const Text('Nowa notatka'),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NewNotePage()),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Szukaj osoby',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (state.unassignedCount > 0)
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: ListTile(
                leading: const Icon(Icons.inbox_outlined),
                title: const Text('Do przypisania'),
                subtitle: Text(notesLabel(state.unassignedCount)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const UnassignedPage()),
                ),
              ),
            ),
          Expanded(
            child: people.isEmpty
                ? Center(
                    child: Text(
                      state.people.isEmpty
                          ? 'Brak teczek. Nagraj pierwszą notatkę albo dodaj osobę.'
                          : 'Nikt nie pasuje do wyszukiwania.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: people.length,
                    itemBuilder: (context, i) {
                      final p = people[i];
                      return ListTile(
                        leading: PersonAvatar(p),
                        title: Text(p.fullName),
                        subtitle: Text(notesLabel(p.noteCount)),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PersonPage(personId: p.id),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
