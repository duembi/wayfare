import 'dart:async';
import 'dart:convert';
import 'dart:math' show Point;

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as maplibre;
import 'package:routes/features/map/application/map_providers.dart';
import 'package:routes/features/navigation/application/navigation_providers.dart';
import 'package:routes/features/route_editor/application/route_editor_controller.dart';
import 'package:routes/features/route_editor/application/route_editor_state.dart';
import 'package:routes/features/route_editor/presentation/routing_failure_l10n.dart';
import 'package:routes/l10n/app_localizations.dart';
import 'package:share_plus/share_plus.dart';

/// Waypoint dairelerinin görsel yarıçapı (piksel).
const _waypointCircleRadius = 8.0;

/// Bir uzun basışın "bu waypoint'e basıldı" sayılması için izin verilen
/// en fazla uzaklık, metre. Ekran/zoom seviyesine göre sabit bir değer —
/// parmak hassasiyeti düşünülerek cömert tutuldu (MapLibre'nin annotation
/// API'si dairelere özel bir uzun-basma callback'i sağlamıyor, bu yüzden
/// haritanın genel `onMapLongClick`'i + en yakın waypoint araması
/// kullanılıyor).
const _longPressHitToleranceM = 40.0;

/// Rota çizim editörü (Sprint 1.3) — "uygulamanın kalbi".
///
/// KRİTİK KISIT (CLAUDE.md kural 4): bu widget `routeEditorControllerProvider`ı
/// `watch` ETMEZ — `ref.listen` ile durum değişikliklerine imperatif
/// tepki verir (dairelerin/çizginin haritadaki karşılıklarını elle
/// günceller). Önizleme panelini AYRI, watch eden bir alt widget'a
/// (`_PreviewPanel`) taşımak bu kısıtı ihlal etmeden UI'nin reaktif
/// kalmasını sağlıyor.
final class RouteEditorScreen extends ConsumerStatefulWidget {
  /// [RouteEditorScreen] oluşturur.
  const RouteEditorScreen({super.key});

  @override
  ConsumerState<RouteEditorScreen> createState() => _RouteEditorScreenState();
}

class _RouteEditorScreenState extends ConsumerState<RouteEditorScreen> {
  maplibre.MapLibreMapController? _controller;
  final Map<String, maplibre.Circle> _circleByWaypointId = {};
  final Map<String, String> _waypointIdByCircleId = {};
  maplibre.Line? _routeLine;
  bool _styleLoaded = false;

  @override
  void dispose() {
    _controller?.onFeatureDrag.remove(_onFeatureDrag);
    super.dispose();
  }

  void _onMapCreated(maplibre.MapLibreMapController controller) {
    _controller = controller..onFeatureDrag.add(_onFeatureDrag);
  }

  Future<void> _onStyleLoaded() async {
    _styleLoaded = true;
    // Editör açıldığında Drift'ten yüklenmiş bir taslak zaten mevcut
    // olabilir (harita hazır olmadan önce state doluydu) — stil hazır
    // olur olmaz mevcut duruma göre bir kerelik senkronize et.
    final state = ref.read(routeEditorControllerProvider);
    await _syncWaypoints(const [], state.waypoints);
    await _syncRouteLine(null, state.plan);
  }

  void _onMapClick(Point<double> point, maplibre.LatLng coordinates) {
    ref
        .read(routeEditorControllerProvider.notifier)
        .addWaypoint(
          LatLng(
            latitude: coordinates.latitude,
            longitude: coordinates.longitude,
          ),
        );
  }

  void _onMapLongClick(
    Point<double> point,
    maplibre.LatLng coordinates,
  ) {
    final tapped = LatLng(
      latitude: coordinates.latitude,
      longitude: coordinates.longitude,
    );
    final waypoints = ref.read(routeEditorControllerProvider).waypoints;
    if (waypoints.isEmpty) return;

    var nearest = waypoints.first;
    var nearestDistance = distanceMeters(tapped, nearest.location);
    for (final waypoint in waypoints.skip(1)) {
      final distance = distanceMeters(tapped, waypoint.location);
      if (distance < nearestDistance) {
        nearest = waypoint;
        nearestDistance = distance;
      }
    }

    if (nearestDistance <= _longPressHitToleranceM) {
      ref
          .read(routeEditorControllerProvider.notifier)
          .deleteWaypoint(nearest.id);
    }
  }

  void _onFeatureDrag(
    Point<double> point,
    maplibre.LatLng origin,
    maplibre.LatLng current,
    maplibre.LatLng delta,
    String id,
    maplibre.Annotation? annotation,
    maplibre.DragEventType eventType,
  ) {
    // Sürükleme sırasında (her frame) HİÇBİR ŞEY yapma — dairenin kendi
    // native sürüklenmesi zaten görsel geri bildirimi sağlıyor. Sadece
    // BİTİŞTE (parmak kalktığında) gerçek komutu çalıştır (bkz.
    // MoveWaypointCommand doc'u: sürüklemenin her karesi için ayrı komut
    // üretmek undo yığınını doldurur).
    if (eventType != maplibre.DragEventType.end) return;

    final waypointId = _waypointIdByCircleId[id];
    if (waypointId == null) return;

    ref
        .read(routeEditorControllerProvider.notifier)
        .moveWaypoint(
          waypointId,
          from: LatLng(latitude: origin.latitude, longitude: origin.longitude),
          to: LatLng(latitude: current.latitude, longitude: current.longitude),
        );
  }

  Future<void> _syncWaypoints(
    List<Waypoint> previous,
    List<Waypoint> next,
  ) async {
    final controller = _controller;
    if (controller == null || !_styleLoaded) return;

    final nextIds = next.map((w) => w.id).toSet();
    final removedIds = _circleByWaypointId.keys
        .where((id) => !nextIds.contains(id))
        .toList();
    for (final waypointId in removedIds) {
      final circle = _circleByWaypointId.remove(waypointId);
      if (circle != null) {
        _waypointIdByCircleId.remove(circle.id);
        await controller.removeCircle(circle);
      }
    }

    for (final waypoint in next) {
      final target = maplibre.LatLng(
        waypoint.location.latitude,
        waypoint.location.longitude,
      );
      final existing = _circleByWaypointId[waypoint.id];
      if (existing == null) {
        final circle = await controller.addCircle(
          maplibre.CircleOptions(
            geometry: target,
            circleRadius: _waypointCircleRadius,
            circleColor: '#2563EB',
            circleStrokeColor: '#FFFFFF',
            circleStrokeWidth: 2,
            draggable: true,
          ),
        );
        _circleByWaypointId[waypoint.id] = circle;
        _waypointIdByCircleId[circle.id] = waypoint.id;
      } else if (existing.options.geometry != target) {
        await controller.updateCircle(
          existing,
          maplibre.CircleOptions(geometry: target),
        );
      }
    }
  }

  Future<void> _syncRouteLine(RoutePlan? previous, RoutePlan? next) async {
    final controller = _controller;
    if (controller == null || !_styleLoaded) return;

    if (next == null || next.fullPolyline.length < 2) {
      final line = _routeLine;
      if (line != null) {
        await controller.removeLine(line);
        _routeLine = null;
      }
      return;
    }

    final points = [
      for (final p in next.fullPolyline)
        maplibre.LatLng(p.latitude, p.longitude),
    ];

    final line = _routeLine;
    if (line == null) {
      _routeLine = await controller.addLine(
        maplibre.LineOptions(
          geometry: points,
          lineColor: '#2563EB',
          lineWidth: 4,
        ),
      );
    } else {
      await controller.updateLine(line, maplibre.LineOptions(geometry: points));
    }
  }

  /// Güncel taslağı bir `.gpx` dosyası olarak OS'un paylaşım sayfasına
  /// (Files'a kaydet / AirDrop / e-posta vb.) devreder. Kendi dosya
  /// kaydetme/izin UI'sını yazmak yerine `share_plus`ın `XFile.fromData`'sı
  /// kullanılıyor — üretilen GPX metni hiç diske YAZILMADAN doğrudan
  /// bellekten paylaşılıyor.
  Future<void> _exportGpx(BuildContext context, AppLocalizations l10n) async {
    final waypoints = ref.read(routeEditorControllerProvider).waypoints;
    if (waypoints.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.routeEditorGpxExportEmptyMessage)),
      );
      return;
    }

    final title = ref.read(routeEditorControllerProvider).title;
    final xmlContent = writeGpx(
      name: (title != null && title.isNotEmpty)
          ? title
          : l10n.routeEditorGpxDefaultRouteName,
      waypoints: waypoints,
    );

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              utf8.encode(xmlContent),
              mimeType: 'application/gpx+xml',
            ),
          ],
          fileNameOverrides: const ['route.gpx'],
        ),
      );
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.routeEditorGpxExportError)));
    }
  }

  /// Bir `.gpx` dosyası seçtirip içeriğini ayrıştırır ve MEVCUT taslağın
  /// waypoint'lerinin YERİNE koyar (bkz.
  /// `RouteEditorController.replaceAllWaypoints` doc'u — neden "değiştir",
  /// "ekle" değil). Seçiciye `FileType.custom, allowedExtensions: ['gpx']`
  /// veriliyor — ÖNCEDEN `FileType.any` kullanılıyordu, gerekçesi "iOS'ta ek
  /// bir UTI bildirimi (Info.plist) gerekebilir" varsayımıydı; bu varsayım
  /// `file_picker_darwin` paketinin KENDİ iOS kaynağı (`IOSFilePickerHandler.
  /// swift`, `resolveCustomContentTypes`) okunarak YANLIŞLANDI: extension'lar
  /// `UTType(filenameExtension:)` ile ÇALIŞMA ANINDA dinamik bir UTType'a
  /// çözülüyor, `public.data`'ya uyan herhangi bir uzantı için Info.plist
  /// bildirimi GEREKMİYOR (o bildirim sadece uygulamanın BAŞKA uygulamalardan
  /// "Aç"ılabilir bir tür olarak görünmesi için gerekli, kendi seçici
  /// çağrımızı FİLTRELEMEK için değil). Geçersiz/GPX-olmayan bir dosya (ör.
  /// uzantısı elle değiştirilmiş) yine de seçilebilir — o durumda zaten
  /// [parseGpx] [GpxParseException] fırlatıp kullanıcıya net bir hata
  /// gösteriyor, bu filtre sadece normal akışta gereksiz dosya
  /// listelenmesini önlüyor.
  Future<void> _importGpx(BuildContext context, AppLocalizations l10n) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['gpx'],
    );
    if (file == null) return;
    if (!context.mounted) return;

    try {
      final bytes = await file.readAsBytes();
      final waypoints = parseGpx(utf8.decode(bytes));
      ref
          .read(routeEditorControllerProvider.notifier)
          .replaceAllWaypoints(waypoints);
    } on GpxParseException {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.routeEditorGpxImportError)));
    } on FormatException {
      // utf8.decode bozuk/GPX-olmayan (ör. ikili) bir dosyada da
      // fırlatabilir — kullanıcı açısından bu da bir "okunamadı" hatası.
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.routeEditorGpxImportError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    // Widget'ı REBUILD etmiyor (watch değil) — sadece dairelerin/çizginin
    // haritadaki karşılıklarını imperatif olarak günceller.
    ref.listen<RouteEditorState>(routeEditorControllerProvider, (
      previous,
      next,
    ) {
      unawaited(
        _syncWaypoints(previous?.waypoints ?? const [], next.waypoints),
      );
      unawaited(_syncRouteLine(previous?.plan, next.plan));
    });

    final initialCamera =
        ref.read(cameraPositionRepositoryProvider).load() ??
        defaultCameraPosition;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.routeEditorTitle),
        actions: [
          IconButton(
            tooltip: l10n.routeEditorImportGpxTooltip,
            onPressed: () => unawaited(_importGpx(context, l10n)),
            icon: const Icon(Icons.file_open_outlined),
          ),
          IconButton(
            tooltip: l10n.routeEditorExportGpxTooltip,
            onPressed: () => unawaited(_exportGpx(context, l10n)),
            icon: const Icon(Icons.ios_share),
          ),
          const _StartNavigationButton(),
        ],
      ),
      body: Stack(
        children: [
          RepaintBoundary(
            child: maplibre.MapLibreMap(
              // MapScreen'deki (Sprint 1.2) aynı gerekçe: defaultValue
              // burada gerçekten gerekli — dart-define verilmezse
              // String.fromEnvironment '' döner (widget'ın kendi
              // varsayılanı değil), harita boş kalır. "redundant" lint'i
              // bunu göremiyor.
              // ignore: avoid_redundant_argument_values
              styleString: const String.fromEnvironment(
                'MAPTILER_STYLE_URL',
                defaultValue: maplibre.MapLibreStyles.demo,
              ),
              initialCameraPosition: maplibre.CameraPosition(
                target: maplibre.LatLng(
                  initialCamera.target.latitude,
                  initialCamera.target.longitude,
                ),
                zoom: initialCamera.zoom,
                bearing: initialCamera.bearing,
              ),
              myLocationEnabled: true,
              onMapCreated: _onMapCreated,
              onStyleLoadedCallback: () => unawaited(_onStyleLoaded()),
              onMapClick: _onMapClick,
              onMapLongClick: _onMapLongClick,
            ),
          ),
          const Positioned(
            left: WfSpacing.md,
            right: WfSpacing.md,
            bottom: WfSpacing.md,
            child: _PreviewPanel(),
          ),
        ],
      ),
    );
  }
}

/// "Navigasyona başla" eylemi — sadece `state.plan != null` iken aktif
/// (canlı Valhalla önizlemesi olmadan navigasyon başlatılamaz, `plan`
/// zaten en az 2 waypoint gerektirir). `_PreviewPanel`'la AYNI gerekçeyle
/// (CLAUDE.md kural 4) `RouteEditorScreen`'in kendisi DEĞİL, AYRI bir
/// `ConsumerWidget` `watch` eder — `select` ile sadece `plan != null`
/// booleanına daralt: `AppBar.actions` her rota isteğinde (mesafe/süre
/// güncellemesi) değil, sadece "artık başlatılabilir mi" durumu
/// DEĞİŞTİĞİNDE rebuild olur, harita widget'ı hiç etkilenmez.
final class _StartNavigationButton extends ConsumerWidget {
  const _StartNavigationButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final canStart = ref.watch(
      routeEditorControllerProvider.select((s) => s.plan != null),
    );

    return IconButton(
      tooltip: l10n.routeEditorStartNavigationTooltip,
      onPressed: canStart ? () => unawaited(_start(context, ref)) : null,
      icon: const Icon(Icons.navigation_outlined),
    );
  }

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    // `select` yukarıda sadece `plan != null`'ı izliyor — TAM (mode dahil)
    // güncel durumu burada, ANDAKİ değeriyle `read` ediyoruz (build() sırasında
    // `watch` edilen daraltılmış değer `mode`'u taşımıyor).
    final state = ref.read(routeEditorControllerProvider);
    final plan = state.plan;
    if (plan == null) return; // Savunmacı — buton zaten devre dışı olurdu.

    await ref
        .read(navigationControllerProvider.notifier)
        .start(plan, mode: state.mode);
    if (!context.mounted) return;
    unawaited(context.push('/navigation'));
  }
}

/// Mesafe/süre/tırmanış önizlemesi, mod seçici ve undo/redo — `watch` eden
/// AYRI bir widget (harita widget'ının kendisi değil), bu yüzden CLAUDE.md
/// kural 4'ü ihlal etmeden serbestçe rebuild olabilir.
final class _PreviewPanel extends ConsumerWidget {
  const _PreviewPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(routeEditorControllerProvider);
    final notifier = ref.watch(routeEditorControllerProvider.notifier);
    final plan = state.plan;

    return WfCard(
      child: Padding(
        padding: const EdgeInsets.all(WfSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // [gerçek cihazda bulunan bug, düzeltildi] Üç seçenek +
                // geri al/ileri al bir `Row`'da sabit genişlikle SIĞMIYOR
                // gerçek telefon ekranlarında (widget testlerinin SABİT
                // test viewport'unda hiç görünmüyordu) — `Expanded` +
                // yatay kaydırma, taşan içerik overflow yerine kaydırılsın
                // diye.
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final mode in TravelMode.values)
                          Padding(
                            padding: const EdgeInsets.only(
                              right: WfSpacing.xs,
                            ),
                            child: ChoiceChip(
                              label: Text(_modeLabel(l10n, mode)),
                              selected: state.mode == mode,
                              onSelected: (_) => notifier.setMode(mode),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.routeEditorUndoTooltip,
                  onPressed: notifier.canUndo ? notifier.undo : null,
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: l10n.routeEditorRedoTooltip,
                  onPressed: notifier.canRedo ? notifier.redo : null,
                  icon: const Icon(Icons.redo),
                ),
              ],
            ),
            if (state.waypoints.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: WfSpacing.sm),
                child: Text(l10n.routeEditorEmptyHint),
              )
            else if (plan != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: WfSpacing.sm),
                child: Row(
                  children: [
                    _StatChip(
                      label: l10n.routeEditorDistanceLabel,
                      value: _formatDistance(plan.totalDistanceM),
                    ),
                    const SizedBox(width: WfSpacing.sm),
                    _StatChip(
                      label: l10n.routeEditorDurationLabel,
                      value: _formatDuration(plan.totalDurationS),
                    ),
                    if (plan.elevationGainM != null) ...[
                      const SizedBox(width: WfSpacing.sm),
                      _StatChip(
                        label: l10n.routeEditorElevationLabel,
                        value: '${plan.elevationGainM!.round()} m',
                      ),
                    ],
                    if (state.isRouting) ...[
                      const SizedBox(width: WfSpacing.sm),
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ],
                  ],
                ),
              )
            else if (state.isRouting)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: WfSpacing.sm),
                child: LinearProgressIndicator(),
              ),
            if (state.routingFailure != null)
              Padding(
                padding: const EdgeInsets.only(top: WfSpacing.xs),
                child: Text(
                  routingFailureMessage(l10n, state.routingFailure!),
                  style:
                      Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _modeLabel(AppLocalizations l10n, TravelMode mode) => switch (mode) {
    TravelMode.walk => l10n.routeEditorModeWalk,
    TravelMode.bike => l10n.routeEditorModeBike,
    TravelMode.scooter => l10n.routeEditorModeScooter,
  };

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String _formatDuration(double seconds) {
    final minutes = (seconds / 60).round();
    if (minutes < 60) return '$minutes dk';
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    return '${hours}sa ${remainingMinutes}dk';
  }
}

final class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(value, style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}
