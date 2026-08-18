// Bu dosya `valhalla_routing_adapter_test.dart`'ın aksine GERÇEK bir
// Valhalla instance'ı GEREKTİRMEZ ve `valhalla` etiketi TAŞIMAZ — bu yüzden
// CI'da da çalışır. Sprint 3.1 geliştirilirken bu ortamda `docker ps`
// çalıştırıldı ve ayakta bir Valhalla container'ı bulunamadı (bkz. görev
// raporu); `ValhallaRoutingAdapter._toManeuvers`'ın Valhalla'nın
// `legs[].maneuvers[]` şemasını doğru ayrıştırdığını GERÇEK bir yanıtla
// doğrulamak yerine, Valhalla'nın herkese açık dokümante edilmiş yanıt
// şekline göre elle yazılmış bir fixture JSON kullanılıyor.
//
// Ağa hiç çıkmadan `ValhallaRoutingAdapter.route`'un TAMAMINI (private
// `_toManeuvers`'a doğrudan erişmek yerine, kamuya açık `route()` API'si
// üzerinden) test edebilmek için Dio'nun `httpClientAdapter`'ı sahte bir
// implementasyonla değiştiriliyor — yeni bir test bağımlılığı (ör. bir
// HTTP mock paketi) eklemeden, zaten `adapters` paketinin bağımlılığı olan
// `dio`'nun kendi genişletme noktası kullanıldı.
import 'dart:convert';
import 'dart:typed_data';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Dio dio;
  late ValhallaRoutingAdapter adapter;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'http://fixture.local'))
      ..httpClientAdapter = _FixtureHttpClientAdapter();
    adapter = ValhallaRoutingAdapter(dio);
  });

  test('Valhalla maneuvers dizisini Maneuver listesine ayrıştırır', () async {
    const a = Waypoint(id: 'a', location: LatLng(latitude: 0, longitude: 0));
    const b = Waypoint(
      id: 'b',
      location: LatLng(latitude: 0, longitude: 0.001),
    );

    final result = await adapter.route(
      waypoints: const [a, b],
      mode: TravelMode.walk,
    );

    final plan = result.valueOrNull;
    expect(plan, isNotNull);
    expect(plan!.segments, hasLength(1));

    final maneuvers = plan.segments.single.maneuvers;
    expect(maneuvers, hasLength(3));

    // 1. manevra: type 1 (Valhalla kStart) -> start, sokak adı taşıyor.
    expect(maneuvers[0].type, ManeuverType.start);
    expect(maneuvers[0].instruction, 'Head north on Test Street.');
    expect(maneuvers[0].streetName, 'Test Street');
    expect(maneuvers[0].distanceM, closeTo(80, 0.01));
    expect(maneuvers[0].durationS, 60);

    // 2. manevra: type 15 (Valhalla kLeft) -> left.
    expect(maneuvers[1].type, ManeuverType.left);
    expect(maneuvers[1].instruction, 'Turn left onto Example Avenue.');
    expect(maneuvers[1].streetName, 'Example Avenue');
    expect(maneuvers[1].distanceM, closeTo(70, 0.01));

    // 3. manevra: type 4 (Valhalla kDestination) -> destination,
    // `street_names` YOK -> streetName null olmalı.
    expect(maneuvers[2].type, ManeuverType.destination);
    expect(maneuvers[2].instruction, 'Your destination is on the right.');
    expect(maneuvers[2].streetName, isNull);
    expect(maneuvers[2].distanceM, closeTo(50, 0.01));

    // Manevra mesafeleri bacağın toplam mesafesine denk gelmeli (Valhalla
    // gerçek yanıtlarında da böyle: manevralar bacağı baştan sona kaplar).
    final maneuverTotal = maneuvers.fold<double>(
      0,
      (sum, m) => sum + m.distanceM,
    );
    expect(maneuverTotal, closeTo(plan.segments.single.distanceM, 0.01));
  });

  test("eşlenmeyen bir Valhalla tip kodu jenerik continue_'a düşer", () {
    // maneuverTypeFromValhalla, adapter'ın kullandığı aynı eşleme
    // fonksiyonu (core paketinden, bkz. Task 2 doc'u) — burada ayrıca,
    // fixture'daki tiplerin DIŞINDA bir kodun beklenen "bilinmeyen -> genel
    // devam" davranışını doğrudan doğruluyoruz.
    expect(maneuverTypeFromValhalla(999), ManeuverType.continue_);
    expect(maneuverTypeFromValhalla(0), ManeuverType.continue_); // kNone
  });
}

final Map<String, Object> _fixtureTripResponse = {
  'trip': {
    'legs': [
      {
        'shape': _encodePolyline(const [
          LatLng(latitude: 0, longitude: 0),
          LatLng(latitude: 0, longitude: 0.0005),
          LatLng(latitude: 0, longitude: 0.001),
        ]),
        'summary': {'length': 0.2, 'time': 150},
        'maneuvers': [
          {
            'type': 1, // kStart
            'instruction': 'Head north on Test Street.',
            'street_names': ['Test Street'],
            'length': 0.08,
            'time': 60,
            'begin_shape_index': 0,
            'end_shape_index': 1,
          },
          {
            'type': 15, // kLeft
            'instruction': 'Turn left onto Example Avenue.',
            'street_names': ['Example Avenue'],
            'length': 0.07,
            'time': 50,
            'begin_shape_index': 1,
            'end_shape_index': 2,
          },
          {
            'type': 4, // kDestination
            'instruction': 'Your destination is on the right.',
            'length': 0.05,
            'time': 40,
            'begin_shape_index': 2,
            'end_shape_index': 2,
          },
        ],
      },
    ],
    'summary': {'length': 0.2, 'time': 150},
  },
};

/// `/height`'a giden istekler için "yükseklik verisi yok" (`null`
/// örnekler) yanıtı — gerçek lokal Valhalla ortamında gözlenen davranışla
/// tutarlı (bkz. `ValhallaRoutingAdapter._elevationGain` doc'u).
final Map<String, Object> _fixtureHeightResponse = {
  'range_height': [
    [0.0, null],
    [200.0, null],
  ],
};

/// Ağa hiç çıkmadan sabit bir JSON yanıtı döndüren, [ValhallaRoutingAdapter]
/// testleri için sahte bir Dio taşıma katmanı.
final class _FixtureHttpClientAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = options.path.contains('height')
        ? _fixtureHeightResponse
        : _fixtureTripResponse;
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Valhalla'nın encoded polyline formatı (Google'ın algoritmasıyla aynı,
/// 1e6 hassasiyetli) — `_decodePolylineInIsolate`'in (adapter dosyasında,
/// private) TERSİ. Testin fixture'ını üretmek için burada bağımsız olarak
/// yeniden yazıldı; adapter'daki decode mantığıyla çapraz kontrol niteliği
/// taşır (biri bozulursa diğeriyle uyuşmaz, testler kırılır).
String _encodePolyline(List<LatLng> points) {
  final buffer = StringBuffer();
  var prevLat = 0;
  var prevLng = 0;

  for (final point in points) {
    final lat = (point.latitude * 1e6).round();
    final lng = (point.longitude * 1e6).round();
    _encodeValue(lat - prevLat, buffer);
    _encodeValue(lng - prevLng, buffer);
    prevLat = lat;
    prevLng = lng;
  }

  return buffer.toString();
}

void _encodeValue(int value, StringBuffer buffer) {
  var shifted = value < 0 ? ~(value << 1) : (value << 1);
  while (shifted >= 0x20) {
    buffer.writeCharCode((0x20 | (shifted & 0x1f)) + 63);
    shifted >>= 5;
  }
  buffer.writeCharCode(shifted + 63);
}
