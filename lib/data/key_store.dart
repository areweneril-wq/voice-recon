import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Przechowuje klucz szyfrowania bazy w systemowym Pęku kluczy (macOS)
/// lub w Android Keystore. Klucz jest generowany przy pierwszym uruchomieniu
/// i nigdy nie opuszcza urządzenia.
class KeyStore {
  KeyStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            // Klasyczny Pęk kluczy nie wymaga profilu provisioningowego,
            // więc aplikację da się zbudować bez konta Apple Developer.
            mOptions: MacOsOptions(usesDataProtectionKeychain: false),
          );

  final FlutterSecureStorage _storage;
  static const _keyName = 'voice_recon.db_key.v1';

  Future<String> databaseKey() async {
    final existing = await _storage.read(key: _keyName);
    if (existing != null) return existing;
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    final key = base64UrlEncode(bytes);
    await _storage.write(key: _keyName, value: key);
    return key;
  }
}
