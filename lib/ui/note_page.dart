import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../domain/models.dart';
import 'assign_page.dart';
import 'common.dart';

/// Podgląd i edycja jednej notatki, przeniesienie do innej teczki, usunięcie.
class NotePage extends StatefulWidget {
  const NotePage({super.key, required this.noteId, this.personId});

  final String noteId;

  /// Teczka, z której otwarto notatkę (`null` = „Do przypisania”).
  final String? personId;

  @override
  State<NotePage> createState() => _NotePageState();
}

class _NotePageState extends State<NotePage> {
  late final Note _note;
  late final TextEditingController _text;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final notes = widget.personId == null
        ? state.unassignedNotes()
        : state.notesFor(widget.personId!);
    _note = notes.firstWhere((n) => n.id == widget.noteId);
    _text = TextEditingController(text: _note.text);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _saveText() {
    context.read<AppState>().updateNote(
      _note.copyWith(text: _text.text.trim()),
    );
    setState(() => _dirty = false);
  }

  Future<void> _reassign() async {
    final state = context.read<AppState>();
    final a = await Navigator.push<Assignment>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AssignPage(text: _text.text, currentPersonId: _note.personId),
      ),
    );
    if (a == null || !mounted) return;
    state.reassignNote(_note.copyWith(text: _text.text.trim()), a);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final state = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Usunąć notatkę?'),
        content: const Text('Notatka zostanie trwale usunięta.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Usuń'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    state.deleteNote(_note.id);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      formatDate(_note.createdAt),
      if (_note.durationMs != null)
        'nagranie ${formatDuration(Duration(milliseconds: _note.durationMs!))}',
    ].join(' · ');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notatka'),
        actions: [
          if (_dirty)
            TextButton.icon(
              onPressed: _saveText,
              icon: const Icon(Icons.save),
              label: const Text('Zapisz'),
            ),
          IconButton(
            tooltip: _note.personId == null
                ? 'Przypisz do osoby'
                : 'Przenieś do innej teczki',
            icon: const Icon(Icons.drive_file_move_outline),
            onPressed: _reassign,
          ),
          IconButton(
            tooltip: 'Usuń',
            icon: const Icon(Icons.delete_outline),
            onPressed: _delete,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            Expanded(
              child: TextField(
                controller: _text,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                onChanged: (_) => setState(() => _dirty = true),
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
