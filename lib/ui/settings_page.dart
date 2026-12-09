import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../services/transcriber.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final Map<SpeechModel, bool> _ready = {};
  SpeechModel? _downloading;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final t = context.read<AppState>().transcriber;
    for (final m in SpeechModel.values) {
      final r = await t.isModelReady(m);
      if (mounted) setState(() => _ready[m] = r);
    }
  }

  Future<void> _download(SpeechModel m) async {
    final state = context.read<AppState>();
    setState(() => _downloading = m);
    try {
      await state.transcriber.downloadModel(m);
      state.speechModel = m;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Nie udało się pobrać modelu: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = null);
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ustawienia')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              'Model rozpoznawania mowy',
              style: theme.textTheme.titleSmall,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Model pobiera się jednorazowo z serwisu Hugging Face (sprawdzana jest suma SHA-256). '
              'Transkrypcja odbywa się w całości na tym komputerze; nagrania nigdzie nie są wysyłane.',
            ),
          ),
          RadioGroup<SpeechModel>(
            groupValue: state.speechModel,
            onChanged: (m) {
              if (m != null && _ready[m] == true) state.speechModel = m;
            },
            child: Column(
              children: [
                for (final m in SpeechModel.values)
                  RadioListTile<SpeechModel>(
                    value: m,
                    enabled: _ready[m] == true,
                    title: Text(m.label),
                    subtitle: Text(switch (_ready[m]) {
                      true => 'Pobrany',
                      false => 'Niepobrany',
                      null => 'Sprawdzanie…',
                    }),
                    secondary: _downloading == m
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : _ready[m] == false
                        ? IconButton(
                            tooltip: 'Pobierz',
                            icon: const Icon(Icons.download),
                            onPressed: _downloading == null
                                ? () => _download(m)
                                : null,
                          )
                        : null,
                  ),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text('Prywatność (RODO)', style: theme.textTheme.titleSmall),
          ),
          const ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Baza zaszyfrowana na urządzeniu'),
            subtitle: Text(
              'Klucz jest przechowywany w Pęku kluczy systemu macOS.',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.mic_off_outlined),
            title: Text('Nagrania nie są przechowywane'),
            subtitle: Text(
              'Po transkrypcji plik audio jest usuwany; zostaje tylko tekst.',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.cloud_off_outlined),
            title: Text('Bez chmury'),
            subtitle: Text(
              'Jedyne połączenie sieciowe to jednorazowe pobranie modelu mowy.',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.delete_sweep_outlined),
            title: Text('Usuwanie danych osoby'),
            subtitle: Text(
              'W teczce osoby: menu ⋮ → „Usuń osobę i wszystkie notatki”.',
            ),
          ),
        ],
      ),
    );
  }
}
