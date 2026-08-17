import 'dart:async';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as maplibre;
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/features/map/application/map_providers.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Ana harita ekranı (Sprint 1.2).
///
/// KRİTİK KISIT (CLAUDE.md kural 4): bu widget konum provider'ını `watch`
/// ETMEZ — sadece `ref.listen` ile izin durumundaki değişikliklere imperatif
/// tepki verir (izin geri alınırsa izin ekranına dön). Kullanıcı konumu
/// göstergesi MapLibre'nin kendi native `myLocationEnabled` puck'ı ile
/// sağlanıyor — bunun için ayrı bir konum stream'i dinlemeye gerek yok.
final class MapScreen extends ConsumerStatefulWidget {
  /// [MapScreen] oluşturur.
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  late final CameraPosition _initialCamera;

  @override
  void initState() {
    super.initState();
    _initialCamera =
        ref.read(cameraPositionRepositoryProvider).load() ??
        defaultCameraPosition;
  }

  Future<void> _centerOnMe() async {
    final mapPort = ref.read(mapPortProvider);
    if (mapPort == null) return;

    final position = await ref.read(locationPortProvider).getCurrentPosition();
    await mapPort.moveCamera(CameraPosition(target: position, zoom: 15));
  }

  void _onCameraIdle() {
    final camera = ref.read(mapPortProvider)?.lastKnownCamera;
    if (camera != null) {
      unawaited(ref.read(cameraPositionRepositoryProvider).save(camera));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    // Widget'ı REBUILD etmiyor (watch değil) — sadece izin oturum sırasında
    // geri alınırsa imperatif olarak izin ekranına döner.
    ref.listen(locationPermissionControllerProvider, (previous, next) {
      final status = next.value;
      if (status != null && status is! LocationPermissionGranted) {
        context.go('/location-permission');
      }
    });

    return Scaffold(
      body: Stack(
        children: [
          RepaintBoundary(
            child: maplibre.MapLibreMap(
              // MapTiler API anahtarı yok (Faz 0'da sağlanmadı) — MapLibre'nin
              // kendi genel demo stiline düşer. Gerçek MapTiler stili
              // eklenince --dart-define=MAPTILER_STYLE_URL=... ile geçilir.
              // defaultValue burada gerçekten gerekli: dart-define
              // verilmezse String.fromEnvironment '' döner (widget'ın kendi
              // varsayılanı değil), harita boş kalırdı — "redundant" lint'i
              // bunu göremiyor.
              // ignore: avoid_redundant_argument_values
              styleString: const String.fromEnvironment(
                'MAPTILER_STYLE_URL',
                defaultValue: maplibre.MapLibreStyles.demo,
              ),
              initialCameraPosition: maplibre.CameraPosition(
                target: maplibre.LatLng(
                  _initialCamera.target.latitude,
                  _initialCamera.target.longitude,
                ),
                zoom: _initialCamera.zoom,
                bearing: _initialCamera.bearing,
              ),
              myLocationEnabled: true,
              onMapCreated: (controller) =>
                  ref.read(mapControllerProvider.notifier).controller =
                      controller,
              onCameraIdle: _onCameraIdle,
            ),
          ),
          Positioned(
            right: WfSpacing.md,
            bottom: WfSpacing.md,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton(
                  heroTag: 'drawRoute',
                  tooltip: l10n.mapDrawRouteTooltip,
                  onPressed: () => context.push('/route-editor'),
                  child: const Icon(Icons.route),
                ),
                const SizedBox(height: WfSpacing.sm),
                FloatingActionButton(
                  heroTag: 'discover',
                  tooltip: l10n.mapDiscoverTooltip,
                  onPressed: () => context.push('/discover'),
                  child: const Icon(Icons.explore),
                ),
                const SizedBox(height: WfSpacing.sm),
                FloatingActionButton(
                  heroTag: 'myProfile',
                  tooltip: l10n.mapMyProfileTooltip,
                  onPressed: () {
                    final userId = ref.read(authPortProvider).currentUser?.id;
                    if (userId != null) {
                      unawaited(context.push('/profile/$userId'));
                    }
                  },
                  child: const Icon(Icons.person),
                ),
                const SizedBox(height: WfSpacing.sm),
                FloatingActionButton(
                  heroTag: 'centerOnMe',
                  tooltip: l10n.mapCenterOnMeTooltip,
                  onPressed: _centerOnMe,
                  child: const Icon(Icons.my_location),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
