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

/// Ana harita ekranı (Sprint 1.2; Faz 3'te pusula-takipli döndürme eklendi).
///
/// KRİTİK KISIT (CLAUDE.md kural 4): bu widget konum/heading provider'larını
/// `watch` ETMEZ — sadece `ref.listen` ile izin durumu/yumuşatılmış pusula
/// değişikliklerine imperatif tepki verir (izin geri alınırsa izin ekranına
/// dön; yön takibi açıkken `MapPort.setBearing` çağır). Kullanıcı konumu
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

  /// Faz 3: pusula yönünü haritaya uygula (varsayılan KAPALI — bkz. sınıf
  /// başı doc'u kural 4, ve bu ekranın `smoothedHeadingProvider`'ı sadece bu
  /// `true` iken dinlediği için AÇIK olmadıkça pusula donanımı hiç dinlenmez).
  bool _followHeading = false;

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

  void _toggleFollowHeading() {
    setState(() => _followHeading = !_followHeading);
    if (!_followHeading) {
      // Kapatınca kuzey-yukarı'ya (0°) dön — task kabul kriteri.
      unawaited(ref.read(mapPortProvider)?.setBearing(0));
    }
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

    // Sadece _followHeading AÇIKKEN dinlenir (kasıtlı — bkz. hem sınıf başı
    // kural 4 hem `smoothedHeadingProvider`'ın `autoDispose` doc'u): bu
    // `ref.listen` çağrısı KOŞULLU, Riverpod bir önceki build'de kayıtlı
    // olup bu build'de tekrar edilmeyen manuel dinleyicileri otomatik
    // kaldırır (bkz. `WidgetRef.listen` doc'u) — takip kapatılınca bu
    // dinleyici de kalkar, provider'ın dispose olmasına izin verir.
    if (_followHeading) {
      ref.listen(smoothedHeadingProvider, (previous, next) {
        final degrees = next.value;
        if (degrees == null) return;
        unawaited(ref.read(mapPortProvider)?.setBearing(degrees));
      });
    }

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
                  heroTag: 'feed',
                  tooltip: l10n.mapFeedTooltip,
                  onPressed: () => context.push('/feed'),
                  child: const Icon(Icons.dynamic_feed),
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
                const SizedBox(height: WfSpacing.sm),
                FloatingActionButton(
                  heroTag: 'followHeading',
                  tooltip: _followHeading
                      ? l10n.mapFollowHeadingDisableTooltip
                      : l10n.mapFollowHeadingEnableTooltip,
                  backgroundColor: _followHeading
                      ? Theme.of(context).colorScheme.primary
                      : null,
                  foregroundColor: _followHeading
                      ? Theme.of(context).colorScheme.onPrimary
                      : null,
                  onPressed: _toggleFollowHeading,
                  child: const Icon(Icons.navigation),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
