import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:routes/features/route_editor/application/debouncer.dart';
import 'package:routes/features/route_editor/application/route_editor_providers.dart';
import 'package:routes/features/route_editor/application/route_editor_state.dart';
import 'package:routes/features/route_editor/domain/add_waypoint_command.dart';
import 'package:routes/features/route_editor/domain/command_stack.dart';
import 'package:routes/features/route_editor/domain/delete_waypoint_command.dart';
import 'package:routes/features/route_editor/domain/move_waypoint_command.dart';
import 'package:routes/features/route_editor/domain/waypoint_editor.dart';
import 'package:uuid/uuid.dart';

/// v1'de tek aktif taslak var (Sprint 1.3 kabul kriteri sadece "uygulama
/// kapanırsa kaybolmasın" istiyor — birden çok taslağı listeleyen bir
/// "taslaklarım" ekranı henüz kapsam dışı, bkz. CLAUDE.md kural 1). Böyle
/// bir ekran eklenirse bu sabit, editöre navigasyon parametresiyle geçilen
/// gerçek bir draftId'ye dönüşür.
const currentDraftId = 'current';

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

  late Future<void> _initialLoad;

  /// `build()` içinde başlatılan, taslağı Drift'ten yükleyen iş —
  /// üretim kodu bunu okumaz (build() bilerek bloklamaz), sadece testler
  /// açılıştaki durumu kontrol etmeden önce yüklemenin bittiğinden emin
  /// olmak için awaitler.
  @visibleForTesting
  Future<void> get initialLoad => _initialLoad;

  @override
  RouteEditorState build() {
    _debouncer = Debouncer(ref.read(routeEditorDebounceDelayProvider));
    ref.onDispose(_debouncer.dispose);
    _initialLoad = _loadDraft();
    return const RouteEditorState.initial();
  }

  Future<void> _loadDraft() async {
    final repo = ref.read(routeDraftRepositoryProvider);
    final draft = await repo.loadDraft(currentDraftId);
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

  /// Her mutasyondan sonra: debounce'lu olarak hem Valhalla'dan güncel
  /// rotayı iste hem de taslağı Drift'e kaydet. Aynı debounce zamanlayıcısı
  /// ikisini de tetikler — ikisi de aynı "kullanıcı düzenlemeyi durdurdu"
  /// sinyaline tepki veriyor, ayrı zamanlayıcılara gerek yok.
  void _afterMutation() {
    _debouncer(() {
      _pendingWork = Future.wait([_requestRoute(), _saveDraft()]);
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

  Future<void> _saveDraft() {
    return ref
        .read(routeDraftRepositoryProvider)
        .saveDraft(
          draftId: currentDraftId,
          title: state.title,
          mode: state.mode,
          waypoints: state.waypoints,
        );
  }
}
