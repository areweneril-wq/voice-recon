import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import 'common.dart';
import 'note_page.dart';

class UnassignedPage extends StatelessWidget {
  const UnassignedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final notes = context.watch<AppState>().unassignedNotes();
    return Scaffold(
      appBar: AppBar(title: const Text('Do przypisania')),
      body: notes.isEmpty
          ? const Center(child: Text('Wszystkie notatki są przypisane.'))
          : ListView(
              padding: const EdgeInsets.all(8),
              children: [
                for (final n in notes)
                  Card(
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
                          builder: (_) => NotePage(noteId: n.id),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
