import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/features/navigation/application/navigation_providers.dart';
import 'package:routes/features/navigation/presentation/navigation_screen.dart';
import 'package:routes/l10n/app_localizations.dart';

final class _NoOpLocationPort implements LocationPort {
  @override
  Stream<LatLng> positionStream() => const Stream.empty();

  @override
  Future<LocationPermissionStatus> checkPermission() =>
      throw UnimplementedError();

  @override
  Future<LocationPermissionStatus> requestPermission() =>
      throw UnimplementedError();

  @override
  Future<bool> openAppSettings() => throw UnimplementedError();

  @override
  Future<bool> openLocationSettings() => throw UnimplementedError();

  @override
  Future<LatLng> getCurrentPosition() => throw UnimplementedError();
}

final class _NoOpTtsPort implements TtsPort {
  @override
  Future<void> speak(String text) async {}

  @override
  Future<void> setLanguage(String languageCode) async {}

  @override
  Future<void> stop() async {}
}

ProviderContainer _buildContainer() {
  return ProviderContainer(
    overrides: [
      locationPortProvider.overrideWithValue(_NoOpLocationPort()),
      ttsPortProvider.overrideWithValue(_NoOpTtsPort()),
    ],
  );
}

Widget _wrap(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(
      // Metin tabanlı assertion'lar locale'e bağımlı olmasın diye açıkça
      // sabitleniyor (bkz. `widget_test.dart`'taki aynı gerekçe).
      locale: Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: NavigationScreen(),
    ),
  );
}

void main() {
  // Ekvator boyunca düz bir hat — bkz. `nav_reducer_test.dart`'taki aynı
  // gerekçe.
  const start = LatLng(latitude: 0, longitude: 0);
  const end = LatLng(latitude: 0, longitude: 0.002);
  final totalLengthM = distanceMeters(start, end);

  RoutePlan buildPlan() => RoutePlan(
    segments: [
      RouteSegment(
        polyline: const [start, end],
        distanceM: totalLengthM,
        durationS: 150,
        maneuvers: [
          Maneuver(
            instruction: 'Sağa dönün',
            type: ManeuverType.right,
            distanceM: totalLengthM,
            durationS: 150,
          ),
        ],
      ),
    ],
    totalDistanceM: totalLengthM,
    totalDurationS: 150,
    elevationGainM: 12,
  );

  // `NavigationController.state`'i doğrudan bu SABİT değere ayarlar —
  // Riverpod'un `Notifier.state`'i tam olarak bu amaçla `@visibleForTesting`
  // işaretli (bkz. `notifier_provider.dart` kaynağı): ekranın "verilen
  // NavState'e göre doğru görünümü seçiyor mu" sorusunu, gerçek konum/TTS
  // akışından (o akış `navigation_controller_test.dart`'ın konusu) TAMAMEN
  // bağımsız sınamak için.
  void setFixedState(ProviderContainer container, NavState fixed) {
    container.read(navigationControllerProvider.notifier).state = fixed;
  }

  testWidgets('NavIdle: boşta mesajı gösterir, iptal düğmesi yok', (
    tester,
  ) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(_wrap(container));

    expect(find.text('Aktif navigasyon yok'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('NavPlanning: yükleniyor göstergesi', (tester) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    setFixedState(container, const NavPlanning());
    await tester.pumpWidget(_wrap(container));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('NavActive: manevra talimatı + kalan mesafe', (tester) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    setFixedState(container, NavActive(buildPlan(), 0, 42));
    await tester.pumpWidget(_wrap(container));

    expect(find.text('Sağa dönün'), findsOneWidget);
    expect(find.text('42 m'), findsOneWidget);
  });

  testWidgets('NavRerouting: yeniden hesaplama göstergesi', (tester) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    setFixedState(container, NavRerouting(buildPlan()));
    await tester.pumpWidget(_wrap(container));

    expect(find.text('Yeniden rota hesaplanıyor…'), findsOneWidget);
  });

  testWidgets('NavOffRoute: rota dışı banner', (tester) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    setFixedState(
      container,
      NavOffRoute(
        plan: buildPlan(),
        currentManeuverIndex: 0,
        since: Duration.zero,
      ),
    );
    await tester.pumpWidget(_wrap(container));

    expect(find.text('Rota dışına çıktınız'), findsOneWidget);
  });

  testWidgets('NavArrived: varış özeti (mesafe/süre/tırmanış), iptal yok', (
    tester,
  ) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    const summary = NavCompletionSummary(
      distanceM: 1200,
      durationS: 900,
      elevationGainM: 30,
    );
    setFixedState(container, const NavArrived(summary));
    await tester.pumpWidget(_wrap(container));

    expect(find.text('Hedefe ulaştınız'), findsOneWidget);
    expect(find.text('1.2 km'), findsOneWidget);
    expect(find.text('15 dk'), findsOneWidget);
    expect(find.text('30 m'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets("iptal düğmesi gerçek cancel() üzerinden NavIdle'a döndürür", (
    tester,
  ) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    setFixedState(container, NavActive(buildPlan(), 0, 42));
    await tester.pumpWidget(_wrap(container));

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();

    expect(find.text('Aktif navigasyon yok'), findsOneWidget);
  });
}
