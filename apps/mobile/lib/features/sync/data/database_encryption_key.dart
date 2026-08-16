import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _keyStorageKey = 'wayfare_offline_db_cipher_key';

/// Şifreli veritabanının anahtarını Keychain/Keystore'dan okur; ilk
/// çalıştırmada kriptografik olarak güvenli rastgele bir anahtar üretip
/// kalıcı olarak yazar (Sprint 1.4 kabul kriteri: "anahtar
/// flutter_secure_storage'da").
Future<String> readOrCreateDatabaseEncryptionKey({
  FlutterSecureStorage storage = const FlutterSecureStorage(),
}) async {
  final existing = await storage.read(key: _keyStorageKey);
  if (existing != null) return existing;

  final random = Random.secure();
  final bytes = List<int>.generate(32, (_) => random.nextInt(256));
  final key = base64UrlEncode(bytes);
  await storage.write(key: _keyStorageKey, value: key);
  return key;
}
