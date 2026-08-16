import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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
/// "uygulama kapanırsa kaybolmasın"). Şifreleme BİLEREK yok — CLAUDE.md §3
/// `sqlcipher_flutter_libs`'i listeliyor ama bu paket pub.dev'de artık
/// `0.7.0+eol` ve açıklaması "Not used anymore, update to version 3.x of
/// package:sqlite3 instead" diyor (doğrulandı); güncel yerine geçen yöntem
/// (SQLite3MultipleCiphers, drift'in kendi dokümantasyonundan doğrulandı)
/// hiç test edilmemiş bir native build-hook mekanizması gerektiriyor. Bu
/// sprint'in kabul kriteri şifreleme İSTEMİYOR — o açıkça Sprint 1.4'te
/// ("SQLCipher ile şifreli; anahtar flutter_secure_storage'da"). Riskli,
/// doğrulanmamış bir entegrasyonu şimdiden zorlamak yerine, şifrelemeyi
/// Sprint 1.4 kendi kapsamında ele alacak.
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

QueryExecutor _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'route_drafts.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
