import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/features/sync/application/sync_providers.dart';
import 'package:routes/features/sync/presentation/connectivity_banner.dart';
import 'package:routes/l10n/app_localizations.dart';

final class _FakeConnectivityPort implements ConnectivityPort {
  final _controller = StreamController<bool>.broadcast();
  bool connected = true;

  @override
  Future<bool> isConnected() async => connected;

  @override
  Stream<bool> onConnectivityChanged() => _controller.stream;

  void emit({required bool value}) {
    connected = value;
    _controller.add(value);
  }

  void dispose() => _controller.close();
}

Widget _wrap(Widget child, ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  late _FakeConnectivityPort fakePort;
  late ProviderContainer container;

  // Bu dosyadaki testlerin 30s timeout'u için bkz. bu dizindeki
  // flutter_test_config.dart — setUpAll() içinden ayarlamak İŞE YARAMIYOR
  // (gerçek bir CI çalışmasıyla doğrulandı: testWidgets() çağrıları
  // main() sırasında, setUpAll'dan ÖNCE zaten kayıtlı varsayılan timeout'u
  // kullanıyor).

  setUp(() {
    fakePort = _FakeConnectivityPort();
    container = ProviderContainer(
      overrides: [connectivityPortProvider.overrideWithValue(fakePort)],
    );
    addTearDown(container.dispose);
    addTearDown(fakePort.dispose);
  });

  testWidgets('çevrimiçiyken hiçbir şey göstermez', (tester) async {
    fakePort.connected = true;
    await tester.pumpWidget(_wrap(const ConnectivityBanner(), container));
    await tester.pump();

    expect(find.byIcon(Icons.cloud_off), findsNothing);
  });

  testWidgets('çevrimdışıyken uyarı şeridini gösterir', (tester) async {
    fakePort.connected = false;
    await tester.pumpWidget(_wrap(const ConnectivityBanner(), container));
    await tester.pump();

    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
  });

  testWidgets('bağlantı kesilince canlı olarak şerit belirir', (
    tester,
  ) async {
    fakePort.connected = true;
    await tester.pumpWidget(_wrap(const ConnectivityBanner(), container));
    await tester.pump();
    expect(find.byIcon(Icons.cloud_off), findsNothing);

    fakePort.emit(value: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
  });
}
