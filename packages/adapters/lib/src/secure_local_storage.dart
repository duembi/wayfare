import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase oturum tokenlarını [FlutterSecureStorage]'da (Keychain/Keystore)
/// saklar. supabase_flutter'ın varsayılanı `SharedPreferences`'tır — bu
/// şifrelenmemiş bir dosyadır, oturum token'ı için yetersiz. Sprint 1.1
/// kabul kriteri: "Token'lar flutter_secure_storage'da".
final class SecureLocalStorage extends LocalStorage {
  /// Varsayılan [FlutterSecureStorage] ayarlarıyla bir depo oluşturur.
  const SecureLocalStorage({
    this.storage = const FlutterSecureStorage(),
    this.persistSessionKey = 'wayfare_supabase_session',
  });

  /// Alttaki güvenli depo.
  final FlutterSecureStorage storage;

  /// Oturumun saklandığı anahtar.
  final String persistSessionKey;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async {
    return storage.containsKey(key: persistSessionKey);
  }

  @override
  Future<String?> accessToken() {
    return storage.read(key: persistSessionKey);
  }

  @override
  Future<void> removePersistedSession() {
    return storage.delete(key: persistSessionKey);
  }

  @override
  Future<void> persistSession(String persistSessionString) {
    return storage.write(key: persistSessionKey, value: persistSessionString);
  }
}
