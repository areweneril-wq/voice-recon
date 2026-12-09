import 'dart:io';

import 'package:whisper_ggml/whisper_ggml.dart';

/// Modele whisper.cpp do wyboru w ustawieniach.
enum SpeechModel {
  base(WhisperModel.base, 'Base (~150 MB, szybki)'),
  small(WhisperModel.small, 'Small (~490 MB, zalecany dla polskiego)'),
  medium(WhisperModel.medium, 'Medium (~1,5 GB, najdokładniejszy)');

  const SpeechModel(this.whisper, this.label);
  final WhisperModel whisper;
  final String label;

  static SpeechModel byName(String? name) => SpeechModel.values.firstWhere(
    (m) => m.name == name,
    orElse: () => SpeechModel.small,
  );
}

/// Lokalna transkrypcja mowy (whisper.cpp przez FFI). Nagranie nie opuszcza
/// urządzenia; z sieci pobierany jest jednorazowo tylko sam model.
class Transcriber {
  final WhisperController _controller = WhisperController();

  Future<bool> isModelReady(SpeechModel model) async {
    final path = await _controller.getPath(model.whisper);
    final file = File(path);
    return await file.exists() &&
        await file.length() == model.whisper.sizeBytes;
  }

  /// Pobiera model (raz) i sprawdza jego sumę SHA-256.
  Future<void> downloadModel(SpeechModel model) =>
      _controller.downloadModel(model.whisper);

  /// Zamienia nagranie na tekst po polsku. [knownNames] (imiona i nazwiska
  /// z katalogu) trafiają do podpowiedzi modelu, co poprawia pisownię nazwisk.
  Future<String> transcribe(
    String wavPath, {
    required SpeechModel model,
    List<String> knownNames = const [],
    void Function(int percent)? onProgress,
  }) async {
    final prompt = knownNames.isEmpty
        ? 'Notatka służbowa po polsku.'
        : 'Notatka służbowa po polsku. Osoby: ${knownNames.take(60).join(', ')}.';
    final result = await _controller.transcribe(
      model: model.whisper,
      audioPath: wavPath,
      lang: 'pl',
      initialPrompt: prompt,
      maxContext: 64,
      keepModelLoaded: true,
      onProgress: onProgress,
    );
    if (result == null) {
      throw Exception('Transkrypcja nie powiodła się.');
    }
    return _clean(result.transcription.text);
  }

  static String _clean(String text) => text
      .replaceAll(RegExp(r'\[[^\]]*\]'), ' ') // [BLANK_AUDIO], [muzyka]
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
