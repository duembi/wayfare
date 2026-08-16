import 'dart:async';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Konum izni rationale ekranı: neden istediğimizi açıklar, izin ister,
/// reddedilirse (kalıcı ya da GPS kapalıysa) ilgili ayarlar sayfasına
/// yönlendirir (Sprint 1.2).
///
/// İzin verilince buradan ayrılma go_router'ın redirect guard'ında yapılır
/// (bkz. `app/router.dart`) — bu ekran sadece izin denemesinden sorumlu.
final class LocationPermissionScreen extends ConsumerStatefulWidget {
  /// [LocationPermissionScreen] oluşturur.
  const LocationPermissionScreen({super.key});

  @override
  ConsumerState<LocationPermissionScreen> createState() =>
      _LocationPermissionScreenState();
}

class _LocationPermissionScreenState
    extends ConsumerState<LocationPermissionScreen> {
  @override
  void initState() {
    super.initState();
    // Ekran açılır açılmaz mevcut durumu (kullanıcıya sormadan) kontrol et.
    unawaited(
      Future.microtask(
        () => ref
            .read(locationPermissionControllerProvider.notifier)
            .checkPermission(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(locationPermissionControllerProvider);
    final controller = ref.read(locationPermissionControllerProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(WfSpacing.md),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.locationRationaleTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: WfSpacing.sm),
                Text(l10n.locationRationaleBody, textAlign: TextAlign.center),
                const SizedBox(height: WfSpacing.lg),
                if (state.isLoading)
                  const CircularProgressIndicator()
                else
                  ..._buildActions(l10n, controller, state.value),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActions(
    AppLocalizations l10n,
    LocationPermissionController controller,
    LocationPermissionStatus? status,
  ) {
    return switch (status) {
      LocationPermissionDeniedForever() => [
        Text(l10n.locationDeniedForeverMessage, textAlign: TextAlign.center),
        const SizedBox(height: WfSpacing.md),
        WfButton.primary(
          label: l10n.locationOpenSettingsButton,
          onPressed: controller.openAppSettings,
        ),
      ],
      LocationServiceDisabled() => [
        Text(l10n.locationServiceDisabledMessage, textAlign: TextAlign.center),
        const SizedBox(height: WfSpacing.md),
        WfButton.primary(
          label: l10n.locationOpenLocationSettingsButton,
          onPressed: controller.openLocationSettings,
        ),
      ],
      LocationPermissionDenied() => [
        Text(l10n.locationDeniedMessage, textAlign: TextAlign.center),
        const SizedBox(height: WfSpacing.md),
        WfButton.primary(
          label: l10n.locationRetryButton,
          onPressed: controller.requestPermission,
        ),
      ],
      LocationPermissionGranted() || null => [
        WfButton.primary(
          label: l10n.locationRationaleAllowButton,
          onPressed: controller.requestPermission,
        ),
      ],
    };
  }
}
