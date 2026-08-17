import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:routes/features/sync/data/database_encryption_key.dart';

part 'route_draft_database.g.dart';

/// Bir rota taslağının kendisi — waypoint'ler ayrı tabloda, foreign key ile.
///
/// `@DataClassName('RouteDraftRow')`: Drift bu tablo için varsayılan olarak
/// `RouteDraft` adında bir satır sınıfı üretirdi — `route_editor/domain/
/// route_draft.dart`'taki asıl domain tipiyle (repository'nin dışa
/// döndürdüğü) isim çakışması yaratıp `ambiguous_import` hatası verdi
/// (gerçek `dart analyze` ile yakalandı). Drift'in ürettiği satır sınıfı
/// implementasyon detayı, domain tipi public API — isim onun kalmalı.
@DataClassName('RouteDraftRow')
class RouteDrafts extends Table {
  /// Cihaz içi kararlı kimlik (ör. uuid).
  TextColumn get id => text()();

  /// Kullanıcının henüz girmemiş olabileceği başlık.
  TextColumn get title => text().nullable()();

  /// `TravelMode.name` olarak saklanır.
  TextColumn get mode => text()();

  /// İlk kayıt anı — güncellemelerde korunur.
  DateTimeColumn get createdAt => dateTime()();

  /// Son kayıt anı.
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Bir taslağın waypoint'leri — [RouteDrafts]'a foreign key, sırası
/// [orderIndex] ile korunur (JSON blob yerine ilişkisel tablo tercih
/// edildi: sıralı sorgu, cascade delete ve tip güvenliği bedavaya gelir).
class RouteDraftWaypoints extends Table {
  /// Waypoint.id ile birebir aynı — Command pattern'in kimliğiyle tutarlı.
  TextColumn get id => text()();

  /// Ait olduğu taslak. Taslak silinince waypoint'leri de silinir.
  TextColumn get draftId =>
      text().references(RouteDrafts, #id, onDelete: KeyAction.cascade)();

  /// Listedeki sırası (0-tabanlı).
  IntColumn get orderIndex => integer()();

  /// Enlem.
  RealColumn get latitude => real()();

  /// Boylam.
  RealColumn get longitude => real()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Rota taslaklarının lokal kalıcılığı (Sprint 1.3 kabul kriteri:
/// "uygulama kapanırsa kaybolmasın").
///
/// [security-auditor bulgusu, ORTA-YÜKSEK, düzeltildi] Sprint 1.3'te
/// şifreleme bilerek ertelenmişti ("Sprint 1.4 kendi kapsamında ele
/// alacak" — bkz. git geçmişi), ama Sprint 1.4 sadece YENİ `AppDatabase`'i
/// (RoutesCache/TracePoints/OutboxEntries) şifreledi, bu veritabanını
/// unuttu. Oysa TAM OLARAK en hassas veriyi taşıyan bu dosyaydı: kullanıcının
/// henüz yayınlamadığı (dolayısıyla 150m gizlilik budaması hiç
/// uygulanmamış) ham waypoint enlem/boylamları — ev/iş adresi olabilir.
/// Artık `AppDatabase`'in kullandığı aynı SQLite3MultipleCiphers mekanizması
/// (kök `pubspec.yaml`'daki `hooks:` bloğu) ile şifreli, ama BAĞIMSIZ bir
/// anahtarla (bkz. `database_encryption_key.dart`'ın `storageKey` parametresi)
/// — iki veritabanının şifreleme yaşam döngüsü kasıtlı olarak ayrı.
@DriftDatabase(tables: [RouteDrafts, RouteDraftWaypoints])
final class RouteDraftDatabase extends _$RouteDraftDatabase {
  /// Verilen executor ile bir veritabanı açar — testler bunu geçici bir
  /// dosyaya yönlendirebilir.
  RouteDraftDatabase(super.e);

  /// Uygulamanın belge dizininde kalıcı bir veritabanı açar (üretim).
  factory RouteDraftDatabase.open() {
    return RouteDraftDatabase(_openConnection());
  }

  @override
  int get schemaVersion => 1;

  // SQLite foreign key kısıtları (bu arada ON DELETE CASCADE) VARSAYILAN
  // OLARAK KAPALI — her bağlantıda ayrı ayrı `PRAGMA foreign_keys = ON`
  // açılmadıkça `onDelete: KeyAction.cascade` tanımı sessizce hiçbir şey
  // yapmaz. Gerçek bir cascade-delete testiyle yakalandı: taslak silindi
  // ama waypoint satırları kaldı. drift bunu otomatik açmıyor, `beforeOpen`
  // migration hook'unda elle yapılması gerekiyor (drift'in kendi SSS'inde
  // de belgelenen bir gotcha).
  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

/// `AppDatabase`'in `wayfare_offline_db_cipher_key`'inden BİLEREK farklı —
/// bkz. sınıf üstü doc.
const _routeDraftsEncryptionKeyStorageKey = 'route_drafts_db_cipher_key';

QueryExecutor _openConnection() {
  return LazyDatabase(() async {
    final key = await readOrCreateDatabaseEncryptionKey(
      storageKey: _routeDraftsEncryptionKeyStorageKey,
    );
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'route_drafts.sqlite'));

    return NativeDatabase.createInBackground(
      file,
      setup: (rawDb) {
        // [key] base64url kodlu (yalnızca A-Z a-z 0-9 - _) — tek tırnak
        // İÇEREMEZ, bu yüzden string interpolasyonu burada güvenli (aynı
        // gerekçe app_database.dart'ta).
        rawDb
          ..execute("PRAGMA key = '$key';")
          ..execute('PRAGMA journal_mode=WAL;');
      },
    );
  });
}
