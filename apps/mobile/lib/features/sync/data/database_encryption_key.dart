import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// `AppDatabase`'in varsayılan `flutter_secure_storage` anahtar adı —
/// [readOrCreateDatabaseEncryptionKey]'in `storageKey` parametresi
/// verilmediğinde kullanılır.
const defaultDatabaseEncryptionKeyStorageKey = 'wayfare_offline_db_cipher_key';

/// Şifreli veritabanının anahtarını Keychain/Keystore'dan okur; ilk
/// çalıştırmada kriptografik olarak güvenli rastgele bir anahtar üretip
/// kalıcı olarak yazar (Sprint 1.4 kabul kriteri: "anahtar
/// flutter_secure_storage'da").
///
/// [storageKey] birden fazla şifreli veritabanının (ör. `AppDatabase` ve
/// `RouteDraftDatabase`) BAĞIMSIZ, birbirinden farklı anahtarlar kullanmasına
/// izin verir — security-auditor bulgusu (route_drafts.sqlite'ın şifresiz
/// kalması) düzeltilirken eklendi, iki veritabanının şifreleme yaşam
/// döngüsünü kasıtlı olarak ayrı tutmak için (biri sızarsa/anahtarı
/// döndürülürse diğeri etkilenmesin).
Future<String> readOrCreateDatabaseEncryptionKey({
  FlutterSecureStorage storage = const FlutterSecureStorage(),
  String storageKey = defaultDatabaseEncryptionKeyStorageKey,
}) async {
  final existing = await storage.read(key: storageKey);
  if (existing != null) return existing;

  final random = Random.secure();
  final bytes = List<int>.generate(32, (_) => random.nextInt(256));
  final key = base64UrlEncode(bytes);
  await storage.write(key: storageKey, value: key);
  return key;
}
