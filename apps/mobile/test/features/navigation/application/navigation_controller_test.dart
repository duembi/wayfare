import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/features/navigation/application/navigation_providers.dart';
import 'package:routes/features/route_editor/application/route_editor_providers.dart';

/// [BackgroundLocationPort]'un sadece `positionStream()`'i gerçekten
/// kullanan sahte implementasyonu — testin verdiği stream'i doğrudan döner.
/// `requestPermission` [permissionBehavior] ile kontrol edilebilir (bkz.
/// "izin reddi/exception başlatmayı ENGELLEMEZ" testi) — diğer metotlar
/// `NavigationController` tarafından hiç çağrılmadığından
/// `UnimplementedError` fırlatır.
final class _FakeBackgroundLocationPort implements BackgroundLocationPort {
  _FakeBackgroundLocationPort(this._stream, {this.permissionBehavior});

  final Stream<LatLng> _stream;

  /// Çağrıldığında `requestPermission()`'ın davranışını belirler —
  /// `null` ise varsayılan olarak `BackgroundLocationPermissionDenied`
  /// döner. Bir exception fırlatmak için bir `Exception` fırlatan bir
  /// closure verilebilir (bkz. "platform exception'ı yutar" testi).
  final BackgroundLocationPermissionStatus Function()? permissionBehavior;

  int requestPermissionCallCount = 0;

  @override
  Stream<LatLng> positionStream({
    BackgroundLocationConfig config = const BackgroundLocationConfig(),
  }) => _stream;

  @override
  Future<BackgroundLocationPermissionStatus> requestPermission() async {
    requestPermissionCallCount++;
    final behavior = permissionBehavior;
    if (behavior == null) {
      return const BackgroundLocationPermissionDenied();
    }
    return behavior();
  }

  @override
  Future<BackgroundLocationPermissionStatus> checkPermission() =>
      throw UnimplementedError();

  @override
  Future<bool> openAppSettings() => throw UnimplementedError();

  @override
  Future<bool> openLocationSettings() => throw UnimplementedError();
}

/// Söylenen her metni ve ayarlanan her dili sırayla kaydeden sahte
/// [TtsPort].
final class _FakeTtsPort implements TtsPort {
  final List<String> spoken = [];
  final List<String> languagesSet = [];

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> setLanguage(String languageCode) async =>
      languagesSet.add(languageCode);

  @override
  Future<void> stop() async {}
}

/// Reroute testleri için kontrol edilebilir sahte [RoutingPort] —
/// `route_editor`'ın `FakeRoutingPort`'unun (o dosyanın çözümü ANINDA
/// tamamlanıyor) aksine, her çağrının [Completer]'ını dışarıda tutar: test
/// "aynı anda iki reroute isteği uçuşmasın" senaryosunu doğrulamak için
/// isteği İSTEDİĞİ AN tamamlayabilmeli (bkz. aşağıdaki "art arda gelen
/// tick'ler" testi).
final class _ControllableRoutingPort implements RoutingPort {
  final List<List<Waypoint>> requestedWaypoints = [];
  final List<TravelMode> requestedModes = [];
  Completer<Result<RoutePlan, RoutingFailure>>? _pending;

  @override
  Future<Result<RoutePlan, RoutingFailure>> route({
    required List<Waypoint> waypoints,
    required TravelMode mode,
  }) {
    requestedWaypoints.add(waypoints);
    requestedModes.add(mode);
    _pending = Completer<Result<RoutePlan, RoutingFailure>>();
    return _pending!.future;
  }

  /// En son bekleyen `route()` çağrısını [result] ile tamamlar.
  void completeLatest(Result<RoutePlan, RoutingFailure> result) {
    _pending?.complete(result);
  }
}

void main() {
  // Ekvator boyunca, sadece boylamı değişen düz bir hat — bkz.
  // `packages/core/test/logic/nav_reducer_test.dart`'taki aynı gerekçe:
  // mesafeler elle doğrulanabilir kalsın diye.
  const start = LatLng(latitude: 0, longitude: 0);
  const end = LatLng(latitude: 0, longitude: 0.002);
  final totalLengthM = distanceMeters(start, end); // ~222.6 m

  LatLng pointAtFraction(double fraction) => LatLng(
    latitude: 0,
    longitude: start.longitude + (end.longitude - start.longitude) * fraction,
  );

  // A -> B -> C çoklu ara-nokta (via-waypoint) reroute testi için B.
  final mid = pointAtFraction(0.5);

  // Nav_reducer_test.dart'ın `buildPlan()`'ıyla aynı iki manevralı plan:
  // ilk manevra rotanın %40'ı, ikincisi kalan %60'ı.
  RoutePlan buildPlan() {
    final maneuvers = [
      Maneuver(
        instruction: 'Sağa dönün',
        type: ManeuverType.right,
        distanceM: totalLengthM * 0.4,
        durationS: 60,
      ),
      Maneuver(
        instruction: 'Hedefe ulaştınız',
        type: ManeuverType.destination,
        distanceM: totalLengthM * 0.6,
        durationS: 90,
      ),
    ];
    return RoutePlan(
      segments: [
        RouteSegment(
          polyline: const [start, end],
          distanceM: totalLengthM,
          durationS: 150,
          maneuvers: maneuvers,
        ),
      ],
      totalDistanceM: totalLengthM,
      totalDurationS: 150,
    );
  }

  /// A (`start`) -> B (`mid`) -> C (`end`), İKİ segmentli (`n` waypoint
  /// için `n - 1` segment, bkz. `RouteSegment` doc'u) bir plan — reroute'un
  /// ARA-noktayı (B) atlamadığını doğrulamak için.
  RoutePlan buildMultiWaypointPlan() {
    final maneuvers = [
      Maneuver(
        instruction: 'Sağa dönün',
        type: ManeuverType.right,
        distanceM: totalLengthM / 2,
        durationS: 60,
      ),
      Maneuver(
        instruction: 'Hedefe ulaştınız',
        type: ManeuverType.destination,
        distanceM: totalLengthM / 2,
        durationS: 90,
      ),
    ];
    return RoutePlan(
      segments: [
        RouteSegment(
          polyline: [start, mid],
          distanceM: totalLengthM / 2,
          durationS: 75,
          maneuvers: [maneuvers[0]],
        ),
        RouteSegment(
          polyline: [mid, end],
          distanceM: totalLengthM / 2,
          durationS: 75,
          maneuvers: [maneuvers[1]],
        ),
      ],
      totalDistanceM: totalLengthM,
      totalDurationS: 150,
    );
  }

  late StreamController<LatLng> positionController;
  late _FakeTtsPort fakeTts;
  late _ControllableRoutingPort fakeRouting;
  late _FakeBackgroundLocationPort fakeBackgroundLocation;
  late ProviderContainer container;

  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    // Cihaz dilini sabitliyoruz ki TTS'in okuduğu metinler (l10n'den gelen
    // off-route/arrived mesajları) locale'e bağımlı olmadan doğrulanabilsin
    // — `widget_test.dart`'taki aynı gerekçeli desen.
    binding.platformDispatcher.localesTestValue = const [Locale('tr')];
    addTearDown(binding.platformDispatcher.clearLocalesTestValue);
    // `NavigationController._resolveLocale` `.locale` (tekil) okuyor —
    // test binding'inde bu, `.locales` (çoğul) ile BAĞIMSIZ ayrı bir alan
    // (gerçek `flutter test` çalıştırmasıyla doğrulandı), o yüzden ikisi
    // de sabitlenmeli.
    binding.platformDispatcher.localeTestValue = const Locale('tr');
    addTearDown(binding.platformDispatcher.clearLocaleTestValue);

    positionController = StreamController<LatLng>.broadcast();
    fakeTts = _FakeTtsPort();
    fakeRouting = _ControllableRoutingPort();
    fakeBackgroundLocation = _FakeBackgroundLocationPort(
      positionController.stream,
    );
    container = ProviderContainer(
      overrides: [
        backgroundLocationPortProvider.overrideWithValue(
          fakeBackgroundLocation,
        ),
        ttsPortProvider.overrideWithValue(fakeTts),
        routingPortProvider.overrideWithValue(fakeRouting),
      ],
    );
    addTearDown(container.dispose);
  });

  tearDown(() async {
    await positionController.close();
  });

  NavigationController controller() =>
      container.read(navigationControllerProvider.notifier);

  test('build() -> NavIdle', () {
    expect(container.read(navigationControllerProvider), isA<NavIdle>());
  });

  test(
    'start() -> NavActive (ilk manevrayla), dili tr-TR yapar, ilk '
    'manevrayı okur',
    () async {
      final plan = buildPlan();
      await controller().start(plan, mode: TravelMode.walk);
      await pumpEventQueue();

      final state = container.read(navigationControllerProvider);
      expect(state, isA<NavActive>());
      expect((state as NavActive).currentManeuverIndex, 0);

      expect(fakeTts.languagesSet, ['tr-TR']);
      expect(fakeTts.spoken, ['Sağa dönün']);
    },
  );

  test(
    'manevra ilerlemesi: eşiği aşan LocationTick sıradaki manevrayı '
    'okur, aşmayan tekrar okutmaz',
    () async {
      final plan = buildPlan();
      await controller().start(plan, mode: TravelMode.walk);
      await pumpEventQueue();
      fakeTts.spoken.clear();

      // %20'ye kadar ilerlemiş — hâlâ ilk manevra sürüyor, TEKRAR okutmamalı.
      positionController.add(pointAtFraction(0.2));
      await pumpEventQueue();
      expect(fakeTts.spoken, isEmpty);
      expect(
        (container.read(navigationControllerProvider) as NavActive)
            .currentManeuverIndex,
        0,
      );

      // %35'e ilerlemiş — ilk manevranın eşiğini geçti, ikinci manevraya
      // geçilmeli ve onun talimatı okunmalı.
      positionController.add(pointAtFraction(0.35));
      await pumpEventQueue();

      final state = container.read(navigationControllerProvider) as NavActive;
      expect(state.currentManeuverIndex, 1);
      expect(fakeTts.spoken, ['Hedefe ulaştınız']);
    },
  );

  test(
    "son manevra da geçilince NavArrived'a geçer ve varış mesajını okur",
    () async {
      final plan = buildPlan();
      await controller().start(plan, mode: TravelMode.walk);
      await pumpEventQueue();

      positionController.add(pointAtFraction(0.35)); // -> ikinci manevra
      await pumpEventQueue();
      fakeTts.spoken.clear();

      positionController.add(pointAtFraction(0.99)); // -> NavArrived
      await pumpEventQueue();

      expect(container.read(navigationControllerProvider), isA<NavArrived>());
      expect(fakeTts.spoken, ['Hedefe ulaştınız']);
    },
  );

  test(
    "rota dışına çıkış NavOffRoute'a geçer, mesajı BİR KEZ okur — "
    "rota dışında kalmaya devam eden tick'ler tekrarlamaz",
    () async {
      final plan = buildPlan();
      await controller().start(plan, mode: TravelMode.walk);
      await pumpEventQueue();
      fakeTts.spoken.clear();

      // Enlemi kaydırarak çoklu çizgiden ~111 m uzağa taşı — eşik
      // (25 m, `kOffRoutePedestrianThresholdM`) çok üzerinde.
      const offRoutePoint = LatLng(latitude: 0.001, longitude: 0.001);

      positionController.add(offRoutePoint);
      await pumpEventQueue();
      expect(
        container.read(navigationControllerProvider),
        isA<NavOffRoute>(),
      );
      expect(fakeTts.spoken, ['Rota dışına çıktınız']);

      positionController.add(offRoutePoint);
      await pumpEventQueue();
      expect(
        container.read(navigationControllerProvider),
        isA<NavOffRoute>(),
      );
      // Hâlâ rota dışında — TEKRAR okutmamalı.
      expect(fakeTts.spoken, ['Rota dışına çıktınız']);
    },
  );

  test(
    "cancel() NavIdle'a döner ve konum dinlemeyi durdurur",
    () async {
      final plan = buildPlan();
      await controller().start(plan, mode: TravelMode.walk);
      await pumpEventQueue();

      controller().cancel();
      expect(container.read(navigationControllerProvider), isA<NavIdle>());

      fakeTts.spoken.clear();
      // Abonelik iptal edildiği için bu artık hiçbir şeyi tetiklememeli.
      positionController.add(pointAtFraction(0.9));
      await pumpEventQueue();

      expect(container.read(navigationControllerProvider), isA<NavIdle>());
      expect(fakeTts.spoken, isEmpty);
    },
  );

  // Rota dışı kalma süresinin `kRerouteThreshold`ı (10 sn) GERÇEKTEN
  // beklemeden aşması için `NavOffRoute.lastTickAt`'i doğrudan geçmişe
  // ayarlıyoruz (bkz. `navigation_screen_test.dart`'taki AYNI teknik —
  // Riverpod `Notifier.state`'i testten dışarıdan atanabilir). Bir sonraki
  // tick, `tick.timestamp - lastTickAt` farkını `since`'e ekleyip eşiği
  // tek adımda aşar — `nav_reducer_test.dart` bu birikim mantığını zaten
  // ayrıca test ediyor, burada sadece eşiği GERÇEKTEN aşan bir durum
  // üretmek yeterli.
  NavOffRoute forceOffRoute(RoutePlan plan) => NavOffRoute(
    plan: plan,
    currentManeuverIndex: 0,
    since: Duration.zero,
    lastTickAt: DateTime.now().subtract(const Duration(seconds: 15)),
  );

  const offRoutePoint = LatLng(latitude: 0.001, longitude: 0.001);

  group('yeniden rota hesaplama (NavRerouting)', () {
    test(
      "kRerouteThreshold'ı (10 sn) GERÇEKTEN aşan, controller'ın KENDİ "
      'positionStream() akışından gelen (state elle ayarlanmadan) iki '
      "rota-dışı tick, organik olarak NavOffRoute -> NavRerouting'e "
      "geçirir — bkz. NavigationController.clock doc'u",
      () async {
        final plan = buildPlan();
        var now = DateTime(2026);
        controller().clock = () => now;

        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        // İlk rota-dışı tick: NavActive -> NavOffRoute (since=0).
        positionController.add(offRoutePoint);
        await pumpEventQueue();
        expect(
          container.read(navigationControllerProvider),
          isA<NavOffRoute>(),
        );

        // Saati eşiğin (10 sn) ÜZERİNDE ilerlet, ikinci rota-dışı tick'i
        // gönder — reducer'ın kendi birikim mantığı (`_advanceOffRoute`)
        // bu tek adımda eşiği aşmalı.
        now = now.add(const Duration(seconds: 11));
        positionController.add(offRoutePoint);
        await pumpEventQueue();

        expect(
          container.read(navigationControllerProvider),
          isA<NavRerouting>(),
        );
      },
    );

    test(
      "NavRerouting'e YENİ girmek route()'u GÜNCEL konum -> plan'ın NİHAİ "
      'varışı ve hatırlanan mode ile TAM BİR kez çağırır',
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.bike);
        await pumpEventQueue();

        controller().state = forceOffRoute(plan);
        positionController.add(offRoutePoint);
        await pumpEventQueue();

        expect(
          container.read(navigationControllerProvider),
          isA<NavRerouting>(),
        );
        expect(fakeRouting.requestedWaypoints, hasLength(1));
        expect(fakeRouting.requestedModes.single, TravelMode.bike);
        final waypoints = fakeRouting.requestedWaypoints.single;
        expect(waypoints, hasLength(2));
        expect(waypoints[0].location, offRoutePoint);
        expect(waypoints[1].location, end); // plan.fullPolyline.last
      },
    );

    test(
      'çoklu ara-nokta (via-waypoint) planında reroute TÜM ara-noktaları '
      'içerir, sadece nihai varışı DEĞİL',
      () async {
        final plan = buildMultiWaypointPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        controller().state = forceOffRoute(plan);
        positionController.add(offRoutePoint);
        await pumpEventQueue();

        final waypoints = fakeRouting.requestedWaypoints.single;
        expect(waypoints, hasLength(3));
        expect(waypoints[0].location, offRoutePoint);
        expect(waypoints[1].location, mid, reason: 'ara-nokta B atlanmamalı');
        expect(waypoints[2].location, end);
      },
    );

    test(
      'reroute BAŞARILI olursa RouteRecalculated dispatch edilir ve yeni '
      "NavActive'e geçilir",
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        controller().state = forceOffRoute(plan);
        positionController.add(offRoutePoint);
        await pumpEventQueue();
        expect(fakeRouting.requestedWaypoints, hasLength(1));

        final newPlan = buildPlan();
        fakeRouting.completeLatest(Ok(newPlan));
        await pumpEventQueue();

        final state = container.read(navigationControllerProvider);
        expect(state, isA<NavActive>());
        expect((state as NavActive).plan, same(newPlan));
      },
    );

    test(
      'reroute BAŞARISIZ olursa çökmez, TTS ile hata okur ve '
      "NavRerouting'de kalır",
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        controller().state = forceOffRoute(plan);
        positionController.add(offRoutePoint);
        await pumpEventQueue();
        fakeTts.spoken.clear();

        fakeRouting.completeLatest(const Err(RoutingNetworkUnavailable()));
        await pumpEventQueue();

        expect(
          container.read(navigationControllerProvider),
          isA<NavRerouting>(),
        );
        expect(fakeTts.spoken, ['Rota yeniden hesaplanamadı']);
      },
    );

    test(
      'reroute BAŞARISIZ olduktan sonra, eşik süresini '
      "(kRerouteRetryThreshold) aşan bir tick route()'u TEKRAR çağırır",
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        controller().state = forceOffRoute(plan);
        positionController.add(offRoutePoint);
        await pumpEventQueue();
        expect(fakeRouting.requestedWaypoints, hasLength(1));

        fakeRouting.completeLatest(const Err(RoutingNetworkUnavailable()));
        await pumpEventQueue();
        expect(
          container.read(navigationControllerProvider),
          isA<NavRerouting>(),
        );

        // Son (başarısız) denemenin zaman damgasını eşiğin ÜZERİNDE bir
        // süre geçmişe zorla — `forceOffRoute`'un `lastTickAt`'i geçmişe
        // alma TEKNİĞİYLE AYNI amaç, gerçekten `kRerouteRetryThreshold`
        // kadar beklemeden (bkz. [NavigationController.lastRerouteAttemptAt]
        // doc'u).
        controller().lastRerouteAttemptAt = DateTime.now().subtract(
          kRerouteRetryThreshold + const Duration(seconds: 1),
        );
        positionController.add(offRoutePoint);
        await pumpEventQueue();

        expect(
          fakeRouting.requestedWaypoints,
          hasLength(2),
          reason: 'eşik aşıldığından route() TEKRAR çağrılmalıydı',
        );
      },
    );

    test(
      "reroute BAŞARISIZ olduktan sonra, eşiği AŞMAYAN bir tick route()'u "
      'TEKRAR çağırmaz',
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        controller().state = forceOffRoute(plan);
        positionController.add(offRoutePoint);
        await pumpEventQueue();
        expect(fakeRouting.requestedWaypoints, hasLength(1));

        fakeRouting.completeLatest(const Err(RoutingNetworkUnavailable()));
        await pumpEventQueue();

        // Eşiği ZORLAMIYORUZ — son deneme zaman damgası hâlâ "az önce" (ilk
        // giriş tick'inin gerçek zamanı). Hemen ardından gelen bu tick,
        // gerçek zamanda sadece milisaniyeler sonra geldiğinden eşiği
        // AŞMAZ.
        positionController.add(offRoutePoint);
        await pumpEventQueue();

        expect(
          fakeRouting.requestedWaypoints,
          hasLength(1),
          reason: 'eşik aşılmadığından route() TEKRAR çağrılmamalıydı',
        );
      },
    );

    test(
      'bir reroute isteği SÜRERKEN gelen ek off-route tetiklemeleri '
      'İKİNCİ bir route() çağrısı YAPMAZ',
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        controller().state = forceOffRoute(plan);
        positionController.add(offRoutePoint);
        await pumpEventQueue();
        expect(
          fakeRouting.requestedWaypoints,
          hasLength(1),
          reason: 'ilk istek atılmış olmalı',
        );

        // İlk istek HÂLÂ bekliyor (completeLatest çağrılmadı) — durumu
        // tekrar NavOffRoute'a zorlayıp eşiği yeniden aştırmak, gerçek bir
        // "reroute sürerken tekrar sapıldı" senaryosunu simüle ediyor.
        controller().state = forceOffRoute(plan);
        positionController.add(offRoutePoint);
        await pumpEventQueue();

        expect(
          fakeRouting.requestedWaypoints,
          hasLength(1),
          reason: '_rerouteInFlight bayrağı ikinci çağrıyı engellemeliydi',
        );

        // İlk istek tamamlanınca akış normale döner.
        final newPlan = buildPlan();
        fakeRouting.completeLatest(Ok(newPlan));
        await pumpEventQueue();
        expect(container.read(navigationControllerProvider), isA<NavActive>());
      },
    );
  });

  group('arka plan konum (BackgroundLocationPort)', () {
    test(
      'start() artık LocationPort DEĞİL, BackgroundLocationPort. '
      "positionStream()'i dinliyor — override edilen sahte port'tan "
      "gelen tick'ler durum makinesine ULAŞIYOR",
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        // positionController (fakeBackgroundLocation'ın stream'i) üzerinden
        // gelen bir tick, gerçekten NavActive'i ilerletiyorsa bu, controller'ın
        // backgroundLocationPortProvider'a abone olduğunun kanıtı — eski
        // LocationPort override edilmediğinden (bu testte hiç yok), eğer
        // controller hâlâ LocationPort dinliyor olsaydı hiçbir override
        // bulunamadığından ProviderContainer bir hata fırlatırdı (gerçek
        // adapter'ı inşa etmeye çalışırdı) ya da tick hiç işlenmezdi.
        positionController.add(pointAtFraction(0.35));
        await pumpEventQueue();

        final state = container.read(navigationControllerProvider);
        expect(state, isA<NavActive>());
        expect((state as NavActive).currentManeuverIndex, 1);
      },
    );

    test(
      'start() her çağrıldığında "her zaman" izni best-effort istenir '
      '(requestPermission bir kez çağrılır)',
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        expect(fakeBackgroundLocation.requestPermissionCallCount, 1);
      },
    );

    test(
      'requestPermission REDDEDİLSE (BackgroundLocationPermissionDenied) '
      'bile start() çökmez, navigasyon normal başlar',
      () async {
        fakeBackgroundLocation = _FakeBackgroundLocationPort(
          positionController.stream,
          permissionBehavior: () => const BackgroundLocationPermissionDenied(),
        );
        container = ProviderContainer(
          overrides: [
            backgroundLocationPortProvider.overrideWithValue(
              fakeBackgroundLocation,
            ),
            ttsPortProvider.overrideWithValue(fakeTts),
            routingPortProvider.overrideWithValue(fakeRouting),
          ],
        );
        addTearDown(container.dispose);

        final plan = buildPlan();
        await container
            .read(navigationControllerProvider.notifier)
            .start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        expect(
          container.read(navigationControllerProvider),
          isA<NavActive>(),
        );
      },
    );

    test(
      'requestPermission bir PLATFORM EXCEPTION fırlatsa bile start() '
      'bunu yutar, navigasyon normal başlar (bkz. görev tanımı — '
      "'denial or platform exception never blocks navigation')",
      () async {
        fakeBackgroundLocation = _FakeBackgroundLocationPort(
          positionController.stream,
          permissionBehavior: () =>
              throw Exception('platform channel unavailable (test)'),
        );
        container = ProviderContainer(
          overrides: [
            backgroundLocationPortProvider.overrideWithValue(
              fakeBackgroundLocation,
            ),
            ttsPortProvider.overrideWithValue(fakeTts),
            routingPortProvider.overrideWithValue(fakeRouting),
          ],
        );
        addTearDown(container.dispose);

        final plan = buildPlan();
        // Exception fırlamıyorsa (await tamamlanıyorsa) test zaten
        // geçer — expect ile ek bir doğrulama.
        await container
            .read(navigationControllerProvider.notifier)
            .start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        expect(
          container.read(navigationControllerProvider),
          isA<NavActive>(),
        );
      },
    );
  });

  group('iz kaydı (TrackPoint biriktirme)', () {
    test(
      "start()'tan itibaren her LocationTick recordedTrack'e ekleniyor",
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();
        expect(
          controller().recordedTrack,
          isEmpty,
          reason: 'start() henüz hiç tick almadı',
        );

        positionController.add(pointAtFraction(0.2));
        await pumpEventQueue();
        positionController.add(pointAtFraction(0.35));
        await pumpEventQueue();

        final track = controller().recordedTrack;
        expect(track, hasLength(2));
        expect(track[0].location, pointAtFraction(0.2));
        expect(track[1].location, pointAtFraction(0.35));
      },
    );

    test('yeni bir start() ÖNCEKİ izi sıfırlar', () async {
      final plan = buildPlan();
      await controller().start(plan, mode: TravelMode.walk);
      await pumpEventQueue();
      positionController.add(pointAtFraction(0.2));
      await pumpEventQueue();
      expect(controller().recordedTrack, hasLength(1));

      await controller().start(buildPlan(), mode: TravelMode.walk);
      await pumpEventQueue();

      expect(controller().recordedTrack, isEmpty);
    });

    test(
      "varışa (NavArrived) ulaşıldıktan SONRA gelen tick'ler artık "
      'kayda eklenmiyor',
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        // İki manevralı `buildPlan()`'da NavArrived'a ulaşmak, diğer
        // testlerdeki (bkz. "son manevra da geçilince...") aynı iki adımı
        // gerektiriyor: önce ikinci manevraya geç, sonra sonuna ulaş.
        positionController.add(pointAtFraction(0.35)); // -> ikinci manevra
        await pumpEventQueue();
        positionController.add(pointAtFraction(0.99)); // -> NavArrived
        await pumpEventQueue();
        expect(
          container.read(navigationControllerProvider),
          isA<NavArrived>(),
        );
        final trackAtArrival = controller().recordedTrack.length;

        positionController.add(pointAtFraction(1)); // varıştan sonraki tick
        await pumpEventQueue();

        expect(controller().recordedTrack, hasLength(trackAtArrival));
      },
    );

    test(
      'currentPlan varış sonrasında da, varıştan HEMEN önceki planda kalır',
      () async {
        final plan = buildPlan();
        await controller().start(plan, mode: TravelMode.walk);
        await pumpEventQueue();

        positionController.add(pointAtFraction(0.99)); // -> NavArrived
        await pumpEventQueue();

        expect(controller().currentPlan, same(plan));
      },
    );
  });
}
