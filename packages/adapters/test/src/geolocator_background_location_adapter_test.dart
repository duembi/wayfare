// GeolocatorBackgroundLocationAdapter'ın izin durumu eşlemesini ve
// izin/platforma göre hangi `LocationSettings` alt tipini (AndroidSettings /
// AppleSettings / generic LocationSettings) inşa ettiğini, GERÇEK bir
// cihaza/servise ihtiyaç duymadan doğrular.
//
// `GeolocatorPlatform.instance` ayarlanabilir bir statik alan olduğu için
// (bkz. geolocator_platform_interface — geolocator'ın kendi test paketinin
// de kullandığı desen) burada mockito gibi yeni bir bağımlılık eklemeden,
// `GeolocatorPlatform`'u extend eden elle yazılmış bir fake kullanılıyor.
//
// Test EDİLMEYEN (gerçek cihaz gerektiren) şeyler: foreground service'in
// gerçekten arka planda hayatta kalıp kalmadığı, bildirimin gerçekten
// gösterilip gösterilmediği, "her zaman" izninin gerçek OS diyaloğu
// davranışı, pil tüketimi. Bunlar bu testin kapsamı DIŞINDA — sadece Dart
// tarafındaki eşleme/dallanma mantığı doğrulanıyor.
import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  late _FakeGeolocatorPlatform fake;
  late GeolocatorBackgroundLocationAdapter adapter;

  setUp(() {
    fake = _FakeGeolocatorPlatform();
    GeolocatorPlatform.instance = fake;
    adapter = const GeolocatorBackgroundLocationAdapter();
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await fake.close();
  });

  group('checkPermission', () {
    test('konum servisi kapalıysa ServiceDisabled döner', () async {
      fake.serviceEnabled = false;
      final status = await adapter.checkPermission();
      expect(status, isA<BackgroundLocationServiceDisabled>());
    });

    test(
      'LocationPermission.always -> BackgroundLocationPermissionGranted',
      () async {
        fake.permission = LocationPermission.always;
        final status = await adapter.checkPermission();
        expect(status, isA<BackgroundLocationPermissionGranted>());
      },
    );

    test(
      'LocationPermission.whileInUse -> WhileInUseOnly (HATA DEĞİL, fallback '
      'durumu)',
      () async {
        fake.permission = LocationPermission.whileInUse;
        final status = await adapter.checkPermission();
        expect(status, isA<BackgroundLocationPermissionWhileInUseOnly>());
      },
    );

    test(
      'LocationPermission.denied -> BackgroundLocationPermissionDenied',
      () async {
        fake.permission = LocationPermission.denied;
        final status = await adapter.checkPermission();
        expect(status, isA<BackgroundLocationPermissionDenied>());
      },
    );

    test(
      'LocationPermission.unableToDetermine -> '
      'BackgroundLocationPermissionDenied',
      () async {
        fake.permission = LocationPermission.unableToDetermine;
        final status = await adapter.checkPermission();
        expect(status, isA<BackgroundLocationPermissionDenied>());
      },
    );

    test(
      'LocationPermission.deniedForever -> '
      'BackgroundLocationPermissionDeniedForever',
      () async {
        fake.permission = LocationPermission.deniedForever;
        final status = await adapter.checkPermission();
        expect(status, isA<BackgroundLocationPermissionDeniedForever>());
      },
    );
  });

  group('requestPermission', () {
    test('checkPermission ile aynı eşlemeyi kullanır', () async {
      fake.permission = LocationPermission.always;
      final status = await adapter.requestPermission();
      expect(status, isA<BackgroundLocationPermissionGranted>());
    });

    test('konum servisi kapalıysa ServiceDisabled döner', () async {
      fake.serviceEnabled = false;
      final status = await adapter.requestPermission();
      expect(status, isA<BackgroundLocationServiceDisabled>());
    });
  });

  group('openAppSettings / openLocationSettings', () {
    test('platforma delege eder', () async {
      expect(await adapter.openAppSettings(), isTrue);
      expect(await adapter.openLocationSettings(), isTrue);
    });
  });

  group('positionStream — Android', () {
    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
    });

    test(
      '"her zaman" izni varken foreground service bildirimi kurulur',
      () async {
        fake.permission = LocationPermission.always;
        const config = BackgroundLocationConfig(
          distanceFilter: 25,
          notificationTitle: 'Başlık',
          notificationText: 'Metin',
          notificationChannelName: 'Kanal',
        );

        final sub = adapter.positionStream(config: config).listen((_) {});
        await pumpEventQueue();

        final settings = fake.lastPositionStreamSettings;
        expect(settings, isA<AndroidSettings>());
        final android = settings! as AndroidSettings;
        expect(android.distanceFilter, 25);
        expect(android.foregroundNotificationConfig, isNotNull);
        expect(
          android.foregroundNotificationConfig!.notificationTitle,
          'Başlık',
        );
        expect(android.foregroundNotificationConfig!.notificationText, 'Metin');
        expect(
          android.foregroundNotificationConfig!.notificationChannelName,
          'Kanal',
        );

        await sub.cancel();
      },
    );

    test('"her zaman" izni YOKKEN (fallback) bildirim kurulmaz, stream yine de '
        'çalışır', () async {
      fake.permission = LocationPermission.whileInUse;

      final sub = adapter.positionStream().listen((_) {});
      await pumpEventQueue();

      final settings = fake.lastPositionStreamSettings;
      expect(settings, isA<AndroidSettings>());
      expect(
        (settings! as AndroidSettings).foregroundNotificationConfig,
        isNull,
      );

      await sub.cancel();
    });

    test('platformdan gelen Position -> LatLng dönüşümü doğru', () async {
      fake.permission = LocationPermission.always;
      final received = <LatLng>[];
      final sub = adapter.positionStream().listen(received.add);
      await pumpEventQueue();

      fake.emit(_position(latitude: 41.0082, longitude: 28.9784));
      await pumpEventQueue();

      expect(received, [const LatLng(latitude: 41.0082, longitude: 28.9784)]);

      await sub.cancel();
    });
  });

  group('positionStream — iOS', () {
    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    });

    test(
      '"her zaman" izni varken allowBackgroundLocationUpdates true',
      () async {
        fake.permission = LocationPermission.always;
        final sub = adapter.positionStream().listen((_) {});
        await pumpEventQueue();

        final settings = fake.lastPositionStreamSettings! as AppleSettings;
        expect(settings.allowBackgroundLocationUpdates, isTrue);
        expect(settings.activityType, ActivityType.fitness);

        await sub.cancel();
      },
    );

    test('"her zaman" izni YOKKEN allowBackgroundLocationUpdates false '
        '(fallback, foreground-only)', () async {
      fake.permission = LocationPermission.whileInUse;
      final sub = adapter.positionStream().listen((_) {});
      await pumpEventQueue();

      final settings = fake.lastPositionStreamSettings! as AppleSettings;
      expect(settings.allowBackgroundLocationUpdates, isFalse);

      await sub.cancel();
    });
  });
}

Position _position({required double latitude, required double longitude}) {
  return Position(
    latitude: latitude,
    longitude: longitude,
    timestamp: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    altitude: 0,
    altitudeAccuracy: 0,
    accuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

/// `GeolocatorPlatform`'u extend eden elle yazılmış bir fake — yalnızca bu
/// testte kullanılan üyeler override edildi, gerisi tabanın kendi
/// `UnimplementedError` fırlatan varsayılan implementasyonuna düşer.
class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  bool serviceEnabled = true;
  LocationPermission permission = LocationPermission.always;
  LocationSettings? lastPositionStreamSettings;

  final StreamController<Position> _positionController =
      StreamController<Position>.broadcast();

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    lastPositionStreamSettings = locationSettings;
    return _positionController.stream;
  }

  void emit(Position position) => _positionController.add(position);

  Future<void> close() => _positionController.close();
}
