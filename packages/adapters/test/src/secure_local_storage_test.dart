import 'package:adapters/adapters.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    // Platform kanalı yerine bellek-içi bir sahte kullan — bu, gerçek
    // Keychain/Keystore'a erişmeden depolama sözleşmesini (yaz/oku/sil)
    // test etmemizi sağlıyor.
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('başlangıçta kalıcı oturum yok', () async {
    const storage = SecureLocalStorage();

    expect(await storage.hasAccessToken(), isFalse);
    expect(await storage.accessToken(), isNull);
  });

  test(
    'persistSession sonrası hasAccessToken/accessToken doğru döner',
    () async {
      const storage = SecureLocalStorage();
      const sessionJson = '{"access_token": "abc", "refresh_token": "def"}';

      await storage.persistSession(sessionJson);

      expect(await storage.hasAccessToken(), isTrue);
      expect(await storage.accessToken(), sessionJson);
    },
  );

  test('removePersistedSession sonrası oturum bir daha bulunamaz', () async {
    const storage = SecureLocalStorage();
    await storage.persistSession('{"access_token": "abc"}');

    await storage.removePersistedSession();

    expect(await storage.hasAccessToken(), isFalse);
    expect(await storage.accessToken(), isNull);
  });

  test(
    'kapat/aç simülasyonu: yeni bir SecureLocalStorage örneği önceki '
    'oturumu bulur (Sprint 1.1 kabul kriteri: "oturum korunuyor")',
    () async {
      const beforeRestart = SecureLocalStorage();
      const sessionJson = '{"access_token": "abc", "refresh_token": "def"}';
      await beforeRestart.persistSession(sessionJson);

      // Uygulama kapatılıp yeniden açıldığında yeni bir instance kurulur;
      // altındaki Keychain/Keystore süreç ömründen bağımsız olduğu için
      // aynı veriye ulaşmalı. Burada aynı mock platform paylaşıldığı için
      // (setUp'ta bir kez ayarlandı) bu senaryoyu birebir simüle ediyoruz.
      const afterRestart = SecureLocalStorage();

      expect(await afterRestart.hasAccessToken(), isTrue);
      expect(await afterRestart.accessToken(), sessionJson);
    },
  );
}
