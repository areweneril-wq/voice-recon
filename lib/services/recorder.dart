import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Nagrywa dźwięk z mikrofonu do pliku WAV 16 kHz mono – dokładnie w formacie,
/// którego oczekuje whisper.cpp, więc nie trzeba niczego konwertować.
class Recorder {
  final AudioRecorder _recorder = AudioRecorder();
  String? _path;
  DateTime? _startedAt;

  Future<bool> hasPermission() => _recorder.hasPermission();

  Stream<Amplitude> amplitude() =>
      _recorder.onAmplitudeChanged(const Duration(milliseconds: 120));

  Future<void> start() async {
    final dir = await getTemporaryDirectory();
    _path = '${dir.path}/nagranie_${DateTime.now().millisecondsSinceEpoch}.wav';
    _startedAt = DateTime.now();
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: _path!,
    );
  }

  /// Kończy nagranie i zwraca ścieżkę do pliku oraz czas trwania.
  Future<(String, Duration)?> stop() async {
    final path = await _recorder.stop();
    final started = _startedAt;
    _startedAt = null;
    if (path == null || started == null) return null;
    return (path, DateTime.now().difference(started));
  }

  Future<void> cancel() async {
    await _recorder.cancel();
    _startedAt = null;
    await discard(_path);
  }

  /// Usuwa plik z nagraniem. Nagrania nie są przechowywane – po transkrypcji
  /// zostaje tylko tekst (minimalizacja danych).
  static Future<void> discard(String? path) async {
    if (path == null) return;
    final f = File(path);
    if (await f.exists()) await f.delete();
  }

  Future<void> dispose() => _recorder.dispose();
}
