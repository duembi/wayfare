import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/features/map/application/map_providers.dart';
import 'package:routes/features/map/presentation/map_screen.dart';
import 'package:routes/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Testin kontrol ettiği tek-stream sahte [HeadingPort] — bkz.
/// navigation_controller_test.dart'taki `_FakeLocationPort` ile aynı desen:
/// tek metotlu port'un tek gerçek metodu, testin verdiği stream'i döner.
final class _FakeHeadingPort implements HeadingPort {
  _FakeHeadingPort(this._controller);

  final StreamController<Heading> _controller;

  @override
  Stream<Heading> headingStream() => _controller.stream;
}

/// `setBearing` çağrılarını sırayla kaydeden sahte [MapPort]. Gerçek bir
/// `MapLibreMapController` widget testinde mevcut olmuyor (`onMapCreated`
/// çağrılana kadar `mapControllerProvider` `null` kalıyor — bkz.
/// `map_providers.dart`), bu yüzden `mapPortProvider`'ı doğrudan bununla
/// override ediyoruz.
final class _FakeMapPort implements MapPort {
  final List<double> bearingCalls = [];

  @override
  Future<void> moveCamera(CameraPosition position) async {}

  @override
  CameraPosition? get lastKnownCamera => null;

  @override
  Future<void> setBearing(double degrees) async {
    bearingCalls.add(degrees);
  }
}

void main() {
  late StreamController<Heading> headingController;
  late _FakeMapPort mapPort;

  Future<Widget> buildScreen() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    headingController = StreamController<Heading>.broadcast();
    mapPort = _FakeMapPort();

    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        headingPortProvider.overrideWithValue(
          _FakeHeadingPort(headingController),
        ),
        mapPortProvider.overrideWithValue(mapPort),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('tr'),
        home: MapScreen(),
      ),
    );
  }

  tearDown(() async {
    await headingController.close();
  });

  testWidgets(
    'yön takibi düğmesi tooltip ile render edilir, varsayılan KAPALI '
    '(Faz 3, harita döndürme)',
    (tester) async {
      await tester.pumpWidget(await buildScreen());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.navigation), findsOneWidget);
      expect(find.byTooltip('Haritayı yönüme göre döndür'), findsOneWidget);
      // Kapalıyken hiçbir bearing çağrısı yapılmamış olmalı.
      expect(mapPort.bearingCalls, isEmpty);
    },
  );

  testWidgets(
    'düğmeye dokunmak çökmez; AÇIKKEN pusula okuması yumuşatılıp bearing '
    'olarak uygulanır; KAPATINCA kuzeye (0°) döner (Faz 3, harita döndürme)',
    (tester) async {
      await tester.pumpWidget(await buildScreen());
      await tester.pumpAndSettle();

      // Aç.
      await tester.tap(find.byTooltip('Haritayı yönüme göre döndür'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Haritayı kuzeye sabitle'), findsOneWidget);

      // Ham bir pusula okuması gönder — HeadingSmoother ilk örnekte ham
      // değeri (dairesel round-trip toleransıyla) doğrudan yansıtır, bkz.
      // heading_smoothing_test.dart.
      headingController.add(const Heading(degrees: 42));
      await tester.pumpAndSettle();

      expect(mapPort.bearingCalls, isNotEmpty);
      expect(mapPort.bearingCalls.last, closeTo(42, 0.001));

      // Kapat — kuzey-yukarı'ya dönmeli.
      await tester.tap(find.byTooltip('Haritayı kuzeye sabitle'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(mapPort.bearingCalls.last, 0.0);

      // Kapalıyken artık yeni okumalar bearing UYGULAMAMALI (dinleyici
      // kaldırıldı — bkz. map_screen.dart'ın koşullu `ref.listen` notu).
      final callCountAfterClose = mapPort.bearingCalls.length;
      headingController.add(const Heading(degrees: 99));
      await tester.pumpAndSettle();
      expect(mapPort.bearingCalls.length, callCountAfterClose);
    },
  );
}
