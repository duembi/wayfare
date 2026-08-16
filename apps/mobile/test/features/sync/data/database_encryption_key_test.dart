import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/features/sync/data/database_encryption_key.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('ilk çağrıda yeni bir anahtar üretir ve kalıcı yazar', () async {
    final key = await readOrCreateDatabaseEncryptionKey();
    expect(key, isNotEmpty);

    const storage = FlutterSecureStorage();
    final persisted = await storage.read(key: 'wayfare_offline_db_cipher_key');
    expect(persisted, key);
  });

  test('ikinci çağrıda AYNI anahtarı döner, yenisini üretmez', () async {
    final first = await readOrCreateDatabaseEncryptionKey();
    final second = await readOrCreateDatabaseEncryptionKey();
    expect(second, first);
  });

  test(
    'üretilen anahtarlar birbirinden farklıdır (gerçekten rastgele)',
    () async {
      final key = await readOrCreateDatabaseEncryptionKey();

      // Depoyu sıfırlayıp YENİDEN üretmeye zorla — iki bağımsız üretim aynı
      // sabit değeri döndürmemeli.
      FlutterSecureStorage.setMockInitialValues({});
      final anotherKey = await readOrCreateDatabaseEncryptionKey();

      expect(key, isNot(anotherKey));
    },
  );
}
