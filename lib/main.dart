import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'data/database.dart';
import 'data/key_store.dart';
import 'services/transcriber.dart';
import 'ui/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VoiceReconApp());
}

Future<AppState> _bootstrap() async {
  final key = await KeyStore().databaseKey();
  final dir = await getApplicationSupportDirectory();
  final db = AppDatabase.open('${dir.path}/voice_recon.db', key: key);
  return AppState(db, Transcriber());
}

class VoiceReconApp extends StatefulWidget {
  const VoiceReconApp({super.key});

  @override
  State<VoiceReconApp> createState() => _VoiceReconAppState();
}

class _VoiceReconAppState extends State<VoiceReconApp> {
  late final Future<AppState> _state = _bootstrap();

  Widget _app(Widget home) => MaterialApp(
    title: 'Notatki',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
    darkTheme: ThemeData(
      colorSchemeSeed: Colors.indigo,
      brightness: Brightness.dark,
      useMaterial3: true,
    ),
    home: home,
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppState>(
      future: _state,
      builder: (context, snap) {
        if (snap.hasError) {
          return _app(
            Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'Nie udało się otworzyć zaszyfrowanej bazy.\n\n${snap.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return _app(
            const Scaffold(body: Center(child: CircularProgressIndicator())),
          );
        }
        // Provider nad MaterialApp, żeby był dostępny na każdym ekranie.
        return ChangeNotifierProvider.value(
          value: snap.data!,
          child: _app(const HomePage()),
        );
      },
    );
  }
}
