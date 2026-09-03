import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/features/route_editor/application/debouncer.dart';
import 'package:routes/features/route_editor/application/draft_id.dart';
import 'package:routes/features/route_editor/application/route_editor_providers.dart';
import 'package:routes/features/route_editor/application/route_editor_state.dart';
import 'package:routes/features/route_editor/domain/add_waypoint_command.dart';
import 'package:routes/features/route_editor/domain/command_stack.dart';
import 'package:routes/features/route_editor/domain/delete_waypoint_command.dart';
import 'package:routes/features/route_editor/domain/move_waypoint_command.dart';
import 'package:routes/features/route_editor/domain/waypoint_editor.dart';
import 'package:routes/features/sync/application/sync_providers.dart';
import 'package:uuid/uuid.dart';

/// bkz. [RouteEditorController].
final routeEditorControllerProvider =
    NotifierProvider<RouteEditorController, RouteEditorState>(
      RouteEditorController.new,
    );

/// Rota çizim editörünün tüm durumunu ve iş mantığını yönetir — Command
/// pattern (undo/redo), debounce'lu Valhalla rota isteği, debounce'lu
/// Drift taslak kaydı. [WaypointEditor]'ı implement eder: [CommandStack]'in
/// çalıştığı "receiver" bizzat bu controller'dır, komutlar `state`'i
/// buradaki insert/removeAt/replaceAt üzerinden değiştirir.
final class RouteEditorController extends Notifier<RouteEditorState>
    implements WaypointEditor {
  final CommandStack _commandStack = CommandStack();
  late final Debouncer _debouncer;
  final Uuid _uuid = const Uuid();
  late String _draftId;

  late Future<void> _initialLoad;

  /// `build()` içinde başlatılan, taslak kimliğini çözüp taslağı Drift'ten
  /// yükleyen iş — üretim kodu bunu okumaz (build() bilerek bloklamaz),
  /// sadece testler açılıştaki durumu kontrol etmeden önce yüklemenin
  /// bittiğinden emin olmak için awaitler.
  @visibleForTesting
  Future<void> get initialLoad => _initialLoad;

  /// Bu editör oturumunun çalıştığı taslağın kararlı kimliği — hem yerel
  /// Drift satırının hem (senkronize edildiyse) sunucudaki `routes.id`
  /// satırının anahtarı. Sadece testler için görünür.
  @visibleForTesting
  String get draftId => _draftId;

  @override
  RouteEditorState build() {
    _debouncer = Debouncer(
      ref.read(routeEditorDebounceDelayProvider),
      createTimer: ref.read(routeEditorTimerFactoryProvider),
    );
    ref.onDispose(_debouncer.dispose);
    _initialLoad = _init();
    return const RouteEditorState.initial();
  }

  Future<void> _init() async {
    _draftId = await readOrCreateDraftId(ref.read(sharedPreferencesProvider));
    await _loadDraft();
  }

  Future<void> _loadDraft() async {
    final repo = ref.read(routeDraftRepositoryProvider);
    final draft = await repo.loadDraft(_draftId);
    if (draft == null) return;
    state = state.copyWith(
      waypoints: draft.waypoints,
      mode: draft.mode,
      title: draft.title,
    );
    if (draft.waypoints.length >= 2) unawaited(_requestRoute());
  }

  // --- WaypointEditor: CommandStack'in doğrudan çalıştığı yüzey. ---

  @override
  List<Waypoint> get waypoints => state.waypoints;

  @override
  void insert(int index, Waypoint waypoint) {
    final updated = List<Waypoint>.of(state.waypoints)..insert(index, waypoint);
    state = state.copyWith(waypoints: updated);
  }

  @override
  void removeAt(int index) {
    final updated = List<Waypoint>.of(state.waypoints)..removeAt(index);
    state = state.copyWith(waypoints: updated);
  }

  @override
  void replaceAt(int index, Waypoint waypoint) {
    final updated = List<Waypoint>.of(state.waypoints);
    updated[index] = waypoint;
    state = state.copyWith(waypoints: updated);
  }

  // --- Sunum katmanının çağırdığı gerçek eylemler. ---

  /// Haritaya dokunuldu — sona (veya [index] verildiyse aranın ortasına)
  /// yeni bir waypoint ekler.
  void addWaypoint(LatLng location, {int? index}) {
    final waypoint = Waypoint(id: _uuid.v4(), location: location);
    _commandStack.execute(
      AddWaypointCommand(
        index: index ?? state.waypoints.length,
        waypoint: waypoint,
      ),
      this,
    );
    _afterMutation();
  }

  /// Bir sürükleme gesture'ı BİTTİĞİNDE (her frame'de değil — bkz.
  /// [MoveWaypointCommand] doc'u) çağrılır.
  void moveWaypoint(
    String waypointId, {
    required LatLng from,
    required LatLng to,
  }) {
    final index = state.waypoints.indexWhere((w) => w.id == waypointId);
    if (index == -1) return;
    _commandStack.execute(
      MoveWaypointCommand(index: index, from: from, to: to),
      this,
    );
    _afterMutation();
  }

  /// Bir waypoint'e uzun basıldığında çağrılır.
  void deleteWaypoint(String waypointId) {
    final index = state.waypoints.indexWhere((w) => w.id == waypointId);
    if (index == -1) return;
    final waypoint = state.waypoints[index];
    _commandStack.execute(
      DeleteWaypointCommand(index: index, waypoint: waypoint),
      this,
    );
    _afterMutation();
  }

  /// Mevcut taslağın TÜM waypoint'lerini [waypoints] ile değiştirir — GPX
  /// içe aktarımının (bkz. `route_editor_screen.dart`) kullandığı tek
  /// giriş noktası.
  ///
  /// TASARIM KARARI — Command pattern'in DIŞINDA, düz bir durum ataması
  /// (tek bir `EditorCommand` olarak modellenmedi): bir GPX dosyası içe
  /// aktarmak kullanıcının "en baştan başla" niyetini taşır — az sayıda
  /// tekil waypoint komutunun aksine burada onlarca nokta birden
  /// değişebilir, bunu TEK bir undo adımına sığdırmak (ör. "eski N
  /// noktayı sakla, yenisini eskisiyle değiştir") mevcut komutların
  /// hiçbirine benzemeyen, sırf bu senaryo için özel bir `EditorCommand`
  /// gerektirirdi — karşılığında kullanıcıya kazandırdığı şey (importu
  /// tek tuşla geri alabilmek) sınırlı. Bunun yerine [CommandStack.clear]
  /// çağrılıyor: importtan ÖNCEKİ undo geçmişi, index'leri artık geçersiz
  /// waypoint'lere işaret edebileceğinden (bkz. o metodun doc'u) güvenle
  /// tutulamaz — kullanıcı yanlış bir dosya içe aktarırsa düzeltme yolu
  /// undo değil, tekrar (doğru) bir dosya içe aktarmak veya elle
  /// düzenlemek.
  void replaceAllWaypoints(List<Waypoint> waypoints) {
    _commandStack.clear();
    state = state.copyWith(waypoints: waypoints);
    _afterMutation();
  }

  /// Ulaşım modunu değiştirir — mevcut waypoint'ler korunur, rota yeniden
  /// hesaplanır (farklı costing farklı bir yol demek).
  void setMode(TravelMode mode) {
    if (mode == state.mode) return;
    state = state.copyWith(mode: mode);
    _afterMutation();
  }

  /// Son eylemi geri alır.
  void undo() {
    if (!_commandStack.canUndo) return;
    _commandStack.undo(this);
    _afterMutation();
  }

  /// Son geri alınan eylemi yineler.
  void redo() {
    if (!_commandStack.canRedo) return;
    _commandStack.redo(this);
    _afterMutation();
  }

  /// Geri alınabilecek bir eylem var mı.
  bool get canUndo => _commandStack.canUndo;

  /// Yinelenebilecek bir eylem var mı.
  bool get canRedo => _commandStack.canRedo;

  Future<void> _pendingWork = Future<void>.value();

  /// Debounce zamanlayıcısı ateşlendikten sonra o anda süren Valhalla +
  /// Drift işini temsil eder. Üretim kodu bunu HİÇ okumaz (mutasyonlar
  /// bilerek arayüzü bloklamaz) — sadece testler için: `unawaited()`
  /// nedeniyle bir testin `tearDown()`'ı hâlâ süren bir Drift yazmasıyla
  /// yarışıp gerçek bir "Channel was closed" hatası üretebiliyordu (canlı
  /// testle yakalandı). Testler artık rastgele bir süre beklemek yerine bu
  /// future'ı awaitleyerek işin bittiğinden emin olabilir.
  @visibleForTesting
  Future<void> get pendingWork => _pendingWork;

  /// Her mutasyondan sonra: debounce'lu olarak (1) Valhalla'dan güncel
  /// rotayı iste, (2) taslağı Drift'e kaydet, (3) taslağı outbox'a
  /// kuyruklayıp hemen bir senkron dener — zaten çevrimiçiyse bağlantı
  /// durumu hiç değişmeyeceği için `outboxAutoSyncProvider`'ın dinlediği
  /// "bağlantı geldi" sinyali hiç tetiklenmez, bu yüzden burada da
  /// AYRICA denenmesi gerekiyor. Aynı debounce zamanlayıcısı üçünü de
  /// tetikler — hepsi aynı "kullanıcı düzenlemeyi durdurdu" sinyaline
  /// tepki veriyor.
  void _afterMutation() {
    _debouncer(() {
      // Yerel Drift kaydı (_saveDraft) ile outbox payload'ına konan
      // 'updatedAt' (_enqueueSyncIfPossible) AYNI zaman damgasını
      // taşımalı — bkz. route_draft_repository.dart'ın `saveDraft`
      // doc'u ve sync_providers.dart'taki çakışma kontrolü.
      final updatedAt = DateTime.now();
      _pendingWork = Future.wait([
        _requestRoute(),
        _saveDraft(updatedAt),
        _enqueueSyncIfPossible(updatedAt),
      ]);
    });
  }

  Future<void> _requestRoute() async {
    if (state.waypoints.length < 2) {
      state = state.copyWith(clearPlan: true, clearRoutingFailure: true);
      return;
    }

    state = state.copyWith(isRouting: true);
    final result = await ref
        .read(routingPortProvider)
        .route(waypoints: state.waypoints, mode: state.mode);

    state = result.when(
      ok: (plan) => state.copyWith(
        plan: plan,
        isRouting: false,
        clearRoutingFailure: true,
      ),
      // Eski plan BİLEREK silinmiyor — bkz. RouteEditorState.plan doc'u.
      err: (failure) =>
          state.copyWith(isRouting: false, routingFailure: failure),
    );
  }

  Future<void> _saveDraft(DateTime updatedAt) {
    return ref
        .read(routeDraftRepositoryProvider)
        .saveDraft(
          draftId: _draftId,
          title: state.title,
          mode: state.mode,
          waypoints: state.waypoints,
          updatedAt: updatedAt,
        );
  }

  /// Taslağı outbox'a kuyruklar (sunucudaki `routes.geom`/`title` `NOT
  /// NULL` olduğu için en az 2 waypoint gerekir) ve hemen bir senkron
  /// dener — çevrimdışıysa bu deneme başarısız olur, girdi kuyrukta
  /// kalır, `outboxAutoSyncProvider` bağlantı gelince tekrar dener.
  ///
  /// TAMAMEN try/catch İÇİNDE: bu, `_afterMutation`'ın diğer iki işiyle
  /// (`_requestRoute`, `_saveDraft`) aynı `Future.wait`'te — senkron
  /// denemesi (ağ/sunucu bağımlı, sıkça başarısız olması BEKLENEN bir
  /// şey) başarısız olursa bile o `Future.wait` bütünüyle reddedilip
  /// yerel düzenlemeyi (rota isteği, taslak kaydı) etkilememeli. Gerçek
  /// bir hata zaten `OutboxRepository.markFailed`'e yazılıp girdi
  /// kuyrukta kalıyor — burada yutulan exception sadece "hemen deneme"
  /// kısmının kendisiyle ilgili (ör. `syncPending()`'in bağımlı olduğu
  /// provider'lar test/geliştirme ortamında henüz kurulu değilse).
  Future<void> _enqueueSyncIfPossible(DateTime updatedAt) async {
    if (state.waypoints.length < 2) return;

    try {
      final title = state.title;
      // routes.title NOT NULL + en az 3 karakter — editörde henüz bir
      // başlık alanı yok (bu sprint'in kapsamı dışı), bu yüzden sunucuya
      // giden veri için sistem varsayılanı kullanılıyor. Yerel taslakta
      // veya UI'da HİÇBİR YERDE saklanmaz/gösterilmez, sadece senkron
      // payload'ında.
      final syncTitle = (title != null && title.length >= 3)
          ? title
          : 'Adsız rota';

      await ref
          .read(outboxRepositoryProvider)
          .enqueue(
            id: _draftId,
            operationType: 'upsert_draft_route',
            payload: {
              'draftId': _draftId,
              'title': syncTitle,
              'mode': state.mode.name,
              // [security-auditor bulgusu, ORTA, DÜZELTİLDİ] handler
              // (`_upsertDraftRoute`, sync_providers.dart) bunu sunucudaki
              // satırın `updated_at`'iyle karşılaştırıp çakışma tespiti
              // yapıyor — draftId'nin OS yedeklemesiyle başka bir cihaza
              // taşınıp orada daha yeni bir yazım oluşması ihtimaline
              // karşı.
              'updatedAt': updatedAt.toUtc().toIso8601String(),
              'waypoints': [
                for (final w in state.waypoints)
                  {'lat': w.location.latitude, 'lng': w.location.longitude},
              ],
            },
          );

      await ref.read(outboxSyncServiceProvider).syncPending();
    } on Object {
      // Bir sonraki başarılı mutasyon döngüsü veya bağlantı-geldi
      // sinyali zaten tekrar deneyecek — burada sessizce vazgeçmek
      // güvenli.
    }
  }
}
