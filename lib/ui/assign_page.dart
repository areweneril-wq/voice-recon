import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../domain/matching/person_matcher.dart';
import '../domain/models.dart';
import 'common.dart';

/// Ekran potwierdzenia: aplikacja proponuje osobę (albo nową teczkę),
/// a użytkownik decyduje. Nic nie jest przypisywane bez jego zgody.
class AssignPage extends StatefulWidget {
  const AssignPage({super.key, required this.text, this.currentPersonId});

  final String text;
  final String? currentPersonId;

  @override
  State<AssignPage> createState() => _AssignPageState();
}

class _AssignPageState extends State<AssignPage> {
  late final MatchResult _result;

  /// Klucz wybranej opcji: `p:id`, `n:indeks` albo `none`.
  String? _choice;
  final Map<int, (String, String)> _newPeople = {};
  Person? _manual;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _result = state.match(widget.text);
    for (var i = 0; i < _result.newPeople.length; i++) {
      final s = _result.newPeople[i];
      _newPeople[i] = (s.firstName, s.lastName);
    }
    final best = _result.best;
    if (best != null && best.score >= 0.7) {
      _choice = 'p:${best.person.id}';
    } else if (best == null && _result.newPeople.isNotEmpty) {
      _choice = 'n:0';
    }
  }

  Future<void> _pickOther() async {
    final picked = await showModalBottomSheet<Person>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _PersonPicker(),
    );
    if (picked != null) {
      setState(() {
        _manual = picked;
        _choice = 'p:${picked.id}';
      });
    }
  }

  Future<void> _editNew(int i) async {
    final (f, l) = _newPeople[i]!;
    final r = await showPersonDialog(context, firstName: f, lastName: l);
    if (r != null) {
      setState(() {
        _newPeople[i] = (r.$1, r.$2);
        _choice = 'n:$i';
      });
    }
  }

  Future<void> _addNew() async {
    final r = await showPersonDialog(context);
    if (r == null) return;
    final i = _newPeople.length;
    setState(() {
      _newPeople[i] = (r.$1, r.$2);
      _choice = 'n:$i';
    });
  }

  void _confirm() {
    final c = _choice;
    if (c == null) return;
    final Assignment a;
    if (c == 'none') {
      a = const LeaveUnassigned();
    } else if (c.startsWith('p:')) {
      a = AssignToPerson(c.substring(2));
    } else {
      final (f, l) = _newPeople[int.parse(c.substring(2))]!;
      a = AssignToNewPerson(f, l);
    }
    Navigator.pop(context, a);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final matchedIds = _result.matches.map((m) => m.person.id).toSet();

    Widget option(
      String key,
      Widget title, {
      Widget? subtitle,
      Widget? secondary,
    }) => RadioListTile<String>(
      value: key,
      title: title,
      subtitle: subtitle,
      secondary: secondary,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Do czyjej teczki?')),
      body: RadioGroup<String>(
        groupValue: _choice,
        onChanged: (v) => setState(() => _choice = v),
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                widget.text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            if (_result.matches.isNotEmpty) ...[
              const _Header('Proponowane osoby z katalogu'),
              for (final m in _result.matches)
                option(
                  'p:${m.person.id}',
                  Text(m.person.fullName),
                  subtitle: Text(
                    'Pewność ${(m.score * 100).round()}% · w tekście: ${m.evidence.join(', ')}'
                    '${m.person.id == widget.currentPersonId ? ' · obecna teczka' : ''}',
                  ),
                  secondary: PersonAvatar(m.person),
                ),
            ],
            if (_newPeople.isNotEmpty) ...[
              const _Header('Nowa teczka'),
              for (final e in _newPeople.entries)
                option(
                  'n:${e.key}',
                  Text('${e.value.$1} ${e.value.$2}'.trim()),
                  subtitle: Text(
                    e.key < _result.newPeople.length
                        ? 'Wykryto w tekście: „${_result.newPeople[e.key].mention}”. Sprawdź pisownię.'
                        : 'Dodana ręcznie',
                  ),
                  secondary: IconButton(
                    tooltip: 'Popraw imię i nazwisko',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _editNew(e.key),
                  ),
                ),
            ],
            if (_result.matches.isEmpty && _newPeople.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Nie rozpoznano w tekście żadnej osoby. Wybierz ją ręcznie.',
                ),
              ),
            const _Header('Inne'),
            if (_manual != null && !matchedIds.contains(_manual!.id))
              option(
                'p:${_manual!.id}',
                Text(_manual!.fullName),
                subtitle: const Text('Wybrana ręcznie'),
                secondary: PersonAvatar(_manual!),
              ),
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('Wybierz inną osobę z katalogu'),
              onTap: _pickOther,
            ),
            ListTile(
              leading: const Icon(Icons.person_add_alt_1),
              title: const Text('Załóż teczkę dla innej osoby'),
              onTap: _addNew,
            ),
            option(
              'none',
              const Text('Zostaw bez przypisania'),
              subtitle: const Text('Notatka trafi do „Do przypisania”'),
            ),
            const SizedBox(height: 80),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            icon: const Icon(Icons.check),
            label: const Text('Potwierdź'),
            onPressed: _choice == null ? null : _confirm,
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

class _PersonPicker extends StatefulWidget {
  const _PersonPicker();

  @override
  State<_PersonPicker> createState() => _PersonPickerState();
}

class _PersonPickerState extends State<_PersonPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final people = context
        .watch<AppState>()
        .people
        .where((p) => p.fullName.toLowerCase().contains(_q.toLowerCase()))
        .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Szukaj',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final p in people)
                  ListTile(
                    leading: PersonAvatar(p),
                    title: Text(p.fullName),
                    onTap: () => Navigator.pop(context, p),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
