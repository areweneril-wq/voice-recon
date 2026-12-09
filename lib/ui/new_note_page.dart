import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../services/recorder.dart';
import 'assign_page.dart';
import 'common.dart';
import 'person_page.dart';
import 'settings_page.dart';

enum _Phase { idle, recording, transcribing }

/// Nagrywanie / dyktowanie notatki, lokalna transkrypcja, edycja tekstu
/// i przejście do przypisania osoby.
class NewNotePage extends StatefulWidget {
  const NewNotePage({super.key});

  @override
  State<NewNotePage> createState() => _NewNotePageState();
}

class _NewNotePageState extends State<NewNotePage> {
  final _recorder = Recorder();
  final _text = TextEditingController();
  _Phase _phase = _Phase.idle;
  Duration _elapsed = Duration.zero;
  Duration _totalRecorded = Duration.zero;
  Timer? _timer;
  double _level = 0;
  StreamSubscription<dynamic>? _ampSub;
  int _progress = 0;
  bool? _modelReady;

  @override
  void initState() {
    super.initState();
    _checkModel();
  }

  Future<void> _checkModel() async {
    final state = context.read<AppState>();
    final ready = await state.transcriber.isModelReady(state.speechModel);
    if (mounted) setState(() => _modelReady = ready);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ampSub?.cancel();
    if (_phase == _Phase.recording) _recorder.cancel();
    _recorder.dispose();
    _text.dispose();
    super.dispose();
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _start() async {
    if (!await _recorder.hasPermission()) {
      _snack(
        'Brak dostępu do mikrofonu. Włącz go w Ustawieniach systemowych → Prywatność.',
      );
      return;
    }
    await _recorder.start();
    _ampSub = _recorder.amplitude().listen((a) {
      // dBFS: -60 (cisza) .. 0 (maksimum)
      setState(() => _level = ((a.current + 60) / 60).clamp(0.0, 1.0));
    });
    final started = DateTime.now();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      setState(() => _elapsed = DateTime.now().difference(started));
    });
    setState(() {
      _phase = _Phase.recording;
      _elapsed = Duration.zero;
    });
  }

  Future<void> _stop() async {
    final state = context.read<AppState>();
    _timer?.cancel();
    await _ampSub?.cancel();
    final r = await _recorder.stop();
    if (r == null) {
      setState(() => _phase = _Phase.idle);
      return;
    }
    final (path, duration) = r;
    _totalRecorded += duration;
    setState(() {
      _phase = _Phase.transcribing;
      _progress = 0;
    });

    try {
      final text = await state.transcriber.transcribe(
        path,
        model: state.speechModel,
        knownNames: [
          for (final p in state.people) ...[p.fullName, ...p.aliases],
        ],
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      // Kolejne nagrania dopisujemy do już istniejącego tekstu.
      final existing = _text.text.trim();
      _text.text = existing.isEmpty ? text : '$existing $text';
    } catch (e) {
      if (mounted) _snack('Błąd transkrypcji: $e');
    } finally {
      await Recorder.discard(path);
      if (mounted) setState(() => _phase = _Phase.idle);
    }
  }

  Future<void> _save() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final state = context.read<AppState>();
    final assignment = await Navigator.push<Assignment>(
      context,
      MaterialPageRoute(builder: (_) => AssignPage(text: text)),
    );
    if (assignment == null || !mounted) return;
    final personId = state.saveNote(
      text,
      assignment,
      durationMs: _totalRecorded == Duration.zero
          ? null
          : _totalRecorded.inMilliseconds,
    );
    final nav = Navigator.of(context);
    if (personId != null) {
      nav.pushReplacement(
        MaterialPageRoute(builder: (_) => PersonPage(personId: personId)),
      );
    } else {
      nav.pop();
      _snack('Notatka czeka w „Do przypisania”.');
    }
  }

  Widget _modelBanner() {
    if (_modelReady != false) return const SizedBox.shrink();
    return MaterialBanner(
      content: const Text(
        'Aby dyktować, pobierz najpierw model rozpoznawania mowy. '
        'Pobiera się raz, potem działa bez internetu. Tekst możesz też wpisać ręcznie.',
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            );
            _checkModel();
          },
          child: const Text('Pobierz model'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy = _phase != _Phase.idle;
    return Scaffold(
      appBar: AppBar(title: const Text('Nowa notatka')),
      body: Column(
        children: [
          _modelBanner(),
          const SizedBox(height: 24),
          _RecordButton(
            recording: _phase == _Phase.recording,
            enabled: _modelReady == true && _phase != _Phase.transcribing,
            level: _level,
            onPressed: _phase == _Phase.recording ? _stop : _start,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: switch (_phase) {
              _Phase.recording => Text(
                formatDuration(_elapsed),
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: scheme.error),
              ),
              _Phase.transcribing => Column(
                children: [
                  Text('Transkrypcja na urządzeniu… $_progress%'),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: 220,
                    child: LinearProgressIndicator(value: _progress / 100),
                  ),
                ],
              ),
              _Phase.idle => Text(
                _text.text.isEmpty
                    ? 'Naciśnij, aby dyktować'
                    : 'Naciśnij, aby dopisać kolejne nagranie',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            },
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _text,
                enabled: !busy,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Tu pojawi się transkrypcja. Możesz ją poprawić albo wpisać notatkę ręcznie.',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.folder_shared_outlined),
                  label: const Text('Dalej: przypisz do osoby'),
                  onPressed: busy || _text.text.trim().isEmpty ? null : _save,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({
    required this.recording,
    required this.enabled,
    required this.level,
    required this.onPressed,
  });

  final bool recording;
  final bool enabled;
  final double level;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = recording ? scheme.error : scheme.primary;
    return SizedBox(
      width: 140,
      height: 140,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: recording ? 96 + 44 * level : 96,
            height: recording ? 96 + 44 * level : 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.18),
            ),
          ),
          SizedBox(
            width: 88,
            height: 88,
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: const CircleBorder(),
                backgroundColor: color,
                padding: EdgeInsets.zero,
              ),
              onPressed: enabled ? onPressed : null,
              child: Icon(recording ? Icons.stop : Icons.mic, size: 40),
            ),
          ),
        ],
      ),
    );
  }
}
