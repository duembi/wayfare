import 'package:core/core.dart';
import 'package:drift/drift.dart';
import 'package:routes/features/route_editor/data/route_draft_database.dart';
import 'package:routes/features/route_editor/domain/route_draft.dart';

/// [RouteDraftDatabase] üzerinde çalışan, domain tiplerini (Waypoint,
/// TravelMode) konuşan repository katmanı — sunum/uygulama katmanı Drift'in
/// üretilmiş `Companion`/row tiplerini hiç görmez.
final class RouteDraftRepository {
  /// [RouteDraftRepository] oluşturur.
  const RouteDraftRepository(this._db);

  final RouteDraftDatabase _db;

  /// Taslağı kaydeder (yoksa oluşturur, varsa üzerine yazar). Waypoint
  /// listesi her seferinde tamamen değiştirilir — kısmi diff yerine basit
  /// sil-ve-yeniden-ekle, editördeki tek bir "taslağı kaydet" operasyonu
  /// için diff karmaşıklığına değmez.
  ///
  /// [updatedAt] verilmezse `DateTime.now()` kullanılır (önceki davranış).
  /// `RouteEditorController._afterMutation` bunu AÇIKÇA geçiriyor — çünkü
  /// aynı anda outbox'a kuyruklanan senkron payload'ı da (bkz.
  /// sync_providers.dart `_upsertDraftRoute`'un çakışma kontrolü) BİREBİR
  /// aynı zaman damgasını taşımalı; iki ayrı `DateTime.now()` çağrısı
  /// (biri burada, biri payload'da) birkaç milisaniye kayabilir ve
  /// karşılaştırmayı tutarsızlaştırabilirdi.
  Future<void> saveDraft({
    required String draftId,
    required TravelMode mode,
    required List<Waypoint> waypoints,
    String? title,
    DateTime? updatedAt,
  }) async {
    await _db.transaction(() async {
      final existing = await (_db.select(
        _db.routeDrafts,
      )..where((d) => d.id.equals(draftId))).getSingleOrNull();
      final now = updatedAt ?? DateTime.now();

      await _db
          .into(_db.routeDrafts)
          .insertOnConflictUpdate(
            RouteDraftsCompanion(
              id: Value(draftId),
              title: Value(title),
              mode: Value(mode.name),
              // createdAt sadece İLK kayıtta şimdi; güncellemede korunur.
              createdAt: Value(existing?.createdAt ?? now),
              updatedAt: Value(now),
            ),
          );

      await (_db.delete(
        _db.routeDraftWaypoints,
      )..where((w) => w.draftId.equals(draftId))).go();

      if (waypoints.isNotEmpty) {
        await _db.batch((batch) {
          batch.insertAll(_db.routeDraftWaypoints, [
            for (final (index, waypoint) in waypoints.indexed)
              RouteDraftWaypointsCompanion.insert(
                id: waypoint.id,
                draftId: draftId,
                orderIndex: index,
                latitude: waypoint.location.latitude,
                longitude: waypoint.location.longitude,
              ),
          ]);
        });
      }
    });
  }

  /// Kaydedilmiş bir taslağı geri yükler. Böyle bir taslak yoksa `null`.
  Future<RouteDraft?> loadDraft(String draftId) async {
    final draftRow = await (_db.select(
      _db.routeDrafts,
    )..where((d) => d.id.equals(draftId))).getSingleOrNull();
    if (draftRow == null) return null;

    final waypointRows =
        await (_db.select(_db.routeDraftWaypoints)
              ..where((w) => w.draftId.equals(draftId))
              ..orderBy([(w) => OrderingTerm.asc(w.orderIndex)]))
            .get();

    return RouteDraft(
      id: draftRow.id,
      title: draftRow.title,
      mode: TravelMode.values.byName(draftRow.mode),
      waypoints: [
        for (final row in waypointRows)
          Waypoint(
            id: row.id,
            location: LatLng(latitude: row.latitude, longitude: row.longitude),
          ),
      ],
    );
  }

  /// Bir taslağı kalıcı olarak siler (ör. rota yayınlandıktan sonra).
  /// İlişkili waypoint satırları `onDelete: KeyAction.cascade` ile otomatik
  /// silinir.
  Future<void> deleteDraft(String draftId) {
    return (_db.delete(
      _db.routeDrafts,
    )..where((d) => d.id.equals(draftId))).go();
  }
}
