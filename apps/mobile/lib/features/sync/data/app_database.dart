import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:routes/features/sync/data/database_encryption_key.dart';

part 'app_database.g.dart';

/// Sunucudan çekilen, çevrimdışı görüntüleme için önbelleğe alınmış bir
/// rotanın özeti — tam geometri değil, keşif listesindeki kadarı.
/// `updatedAt` çakışma çözümünün dayandığı alan (Sprint 1.4: "sunucu
/// otoritedir — updated_at karşılaştırması").
class RoutesCache extends Table {
  /// Sunucudaki rota kimliği.
  TextColumn get id => text()();

  /// Başlık.
  TextColumn get title => text()();

  /// `TravelMode.name` olarak saklanır.
  TextColumn get mode => text()();

  /// Toplam mesafe, metre.
  RealColumn get distanceM => real()();

  /// Tahmini süre, saniye — sunucuda da nullable olabilir.
  RealColumn get durationS => real().nullable()();

  /// Denormalize sayaçlar — sunucudaki `routes.star_count`'un anlık
  /// kopyası, offline görüntüleme için.
  IntColumn get starCount => integer().withDefault(const Constant(0))();

  /// bkz. [starCount].
  IntColumn get commentCount => integer().withDefault(const Constant(0))();

  /// Sunucudaki `updated_at` — çakışma çözümü bunu karşılaştırır.
  DateTimeColumn get updatedAt => dateTime()();

  /// Bu satırın yerel olarak ne zaman önbelleğe alındığı.
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// [RoutesCache]'in basitleştirilmiş önizleme çizgisi — route_editor'daki
/// RouteDraftWaypoints ile aynı gerekçeyle JSON blob değil, sıralı
/// ilişkisel tablo.
class RoutesCachePoints extends Table {
  /// Kararlı satır kimliği.
  TextColumn get id => text()();

  /// Ait olduğu önbellek satırı. O silinince noktalar da silinir.
  TextColumn get routeId =>
      text().references(RoutesCache, #id, onDelete: KeyAction.cascade)();

  /// Listedeki sırası (0-tabanlı).
  IntColumn get orderIndex => integer()();

  /// Enlem.
  RealColumn get latitude => real()();

  /// Boylam.
  RealColumn get longitude => real()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Bir GPS iz noktası — rota takibi/kaydı sırasında toplanan ham konum
/// örnekleri. `sessionId` aynı takip oturumunun noktalarını gruplar (henüz
/// ayrı bir "session" tablosu yok — bu, hangi özelliğin önce geleceğine
/// bağlı, şimdiden fazladan bir tablo eklemek kapsam dışı).
class TracePoints extends Table {
  /// Kararlı satır kimliği.
  TextColumn get id => text()();

  /// Aynı takip oturumuna ait noktaları gruplar.
  TextColumn get sessionId => text()();

  /// Enlem.
  RealColumn get latitude => real()();

  /// Boylam.
  RealColumn get longitude => real()();

  /// Yükseklik, metre — GPS her zaman sağlamaz.
  RealColumn get altitudeM => real().nullable()();

  /// Konum doğruluğu, metre — GPS her zaman sağlamaz.
  RealColumn get accuracyM => real().nullable()();

  /// Örneklenme anı.
  DateTimeColumn get recordedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Offline yazmaların kuyruğu — outbox deseni (Sprint 1.4). [id] BİLEREK
/// istemcide (cihazda) üretilir ve idempotency key olarak kullanılır:
/// bağlantı kesilip senkronizasyon iki kez denenirse (ör. uygulama
/// senkron sırasında kapanırsa) sunucu aynı [id]'yi ikinci kez görüp
/// çift kayıt oluşturmak yerine reddedebilir/yok sayabilir — kabul
/// kriteri "çift kayıt YOK" bunu gerektiriyor.
class OutboxEntries extends Table {
  /// İstemcide üretilen idempotency key (uuid).
  TextColumn get id => text()();

  /// Hangi işlem — ör. `'publish_route'`, `'star_route'`. Sunucu tarafı
  /// endpoint'ler henüz yok (Faz 2), bu yüzden kapalı bir enum yerine
  /// açık uçlu text — yeni işlem türleri şema değişikliği gerektirmeden
  /// eklenebilir.
  TextColumn get operationType => text()();

  /// İşlemin JSON kodlanmış gövdesi.
  TextColumn get payloadJson => text()();

  /// Kuyruğa girdiği an.
  DateTimeColumn get createdAt => dateTime()();

  /// `pending` | `syncing` | `failed`.
  TextColumn get status => text().withDefault(const Constant('pending'))();

  /// Başarısız deneme sayısı.
  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  /// Son hatanın mesajı (teşhis amaçlı, kullanıcıya gösterilmez).
  TextColumn get lastError => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Uygulamanın offline-first senkronizasyon veritabanı (Sprint 1.4).
///
/// ŞİFRELİ — CLAUDE.md §3'ün andığı `sqlcipher_flutter_libs` artık
/// pub.dev'de `0.7.0+eol` (doğrulandı, bkz. Sprint 1.3 notları); yerine
/// geçen yöntem SQLite3MultipleCiphers, kök `pubspec.yaml`'daki
/// `hooks: user_defines: sqlite3: source: sqlite3mc` bloğu ile etkin.
/// GERÇEKTEN test edildi (bu sınıfın dışında, izole bir `dart run`
/// betiğiyle): `PRAGMA cipher` `chacha20` döndü, ham dosya baytlarında
/// düz metin YOK.
///
/// **Bilinen sınır (gerçek testle bulundu):** native build hook'ları
/// `flutter test` ortamında TETİKLENMİYOR — sadece çıplak `dart run` ve
/// gerçek `flutter run`/`build`'de çalışıyor. Bu yüzden bu veritabanının
/// testleri (CRUD mantığı, outbox davranışı) `flutter test` altında
/// ŞİFRELENMEMİŞ düz SQLite'a karşı çalışır — bu, test edilen iş
/// mantığının doğruluğunu etkilemez (şifreleme salt taşıma katmanı),
/// ama "dosya gerçekten şifreli mi" iddiasını `flutter test` içinden
/// doğrulayamayız. Anahtar üretimi/okuması (`database_encryption_key.dart`)
/// ayrıca test edilir.
@DriftDatabase(
  tables: [RoutesCache, RoutesCachePoints, TracePoints, OutboxEntries],
)
final class AppDatabase extends _$AppDatabase {
  /// Verilen executor ile bir veritabanı açar — testler bunu geçici bir
  /// dosyaya yönlendirebilir.
  AppDatabase(super.e);

  /// Uygulamanın belge dizininde şifreli, kalıcı bir veritabanı açar.
  factory AppDatabase.open() {
    return AppDatabase(_openConnection());
  }

  @override
  int get schemaVersion => 1;

  // RouteDraftDatabase'deki aynı gerekçe (Sprint 1.3): SQLite foreign key
  // kısıtları varsayılan kapalı, her bağlantıda elle açılmalı.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

QueryExecutor _openConnection() {
  return LazyDatabase(() async {
    final key = await readOrCreateDatabaseEncryptionKey();
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'wayfare_offline.sqlite'));

    return NativeDatabase.createInBackground(
      file,
      setup: (rawDb) {
        // [key] base64url kodlu (yalnızca A-Z a-z 0-9 - _) — tek tırnak
        // İÇEREMEZ, bu yüzden string interpolasyonu burada güvenli.
        // Sprint 1.4: "PRAGMA journal_mode=WAL".
        rawDb
          ..execute("PRAGMA key = '$key';")
          ..execute('PRAGMA journal_mode=WAL;');
      },
    );
  });
}
