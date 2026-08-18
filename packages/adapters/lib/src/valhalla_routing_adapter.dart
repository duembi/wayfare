import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show compute;

/// [RoutingPort]'un Valhalla implementasyonu.
///
/// [_dio]'nun `baseUrl`'i çağıran taraf (apps/mobile provider katmanı)
/// tarafından ayarlanır — bu sınıf hangi Valhalla instance'ına konuştuğunu
/// bilmez, tıpkı SupabaseAuthAdapter'ın hazır bir `SupabaseClient` alması
/// gibi.
///
/// Hata eşlemesi lokal Valhalla'ya karşı gerçekten denenip gözlenen
/// davranışa dayanıyor: geçersiz/ulaşılamaz konumlar HTTP 400 + gövdede
/// `error_code`/`error` döner (ör. `{"error_code":171,"error":"No suitable
/// edges near location"}`); bağlantı/timeout `DioException` fırlatır.
final class ValhallaRoutingAdapter implements RoutingPort {
  /// Verilen Dio istemcisi üzerinden çalışan bir adapter oluşturur.
  const ValhallaRoutingAdapter(this._dio);

  final Dio _dio;

  /// Basitleştirilmiş kayıt öncesi tolerans (~5m) burada DEĞİL — bu adapter
  /// ham, yola oturtulmuş geometriyi döner. ST_Simplify kayıt anında
  /// PostGIS'te (`0003_routes.sql`'deki `before_route_save` trigger'ı)
  /// uygulanıyor, iki yerde aynı işi tekrarlamamak için.
  @override
  Future<Result<RoutePlan, RoutingFailure>> route({
    required List<Waypoint> waypoints,
    required TravelMode mode,
  }) async {
    if (waypoints.length < 2) {
      return const Err(InvalidWaypoints());
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/route',
        data: {
          'locations': [
            for (final waypoint in waypoints)
              {
                'lat': waypoint.location.latitude,
                'lon': waypoint.location.longitude,
              },
          ],
          'costing': _costing(mode),
          'units': 'kilometers',
        },
      );

      final trip = response.data!['trip'] as Map<String, dynamic>;
      final legs = (trip['legs'] as List<dynamic>).cast<Map<String, dynamic>>();
      final summary = trip['summary'] as Map<String, dynamic>;

      final segments = await Future.wait([
        for (final leg in legs) _toSegment(leg),
      ]);

      return Ok(
        RoutePlan(
          segments: segments,
          // Valhalla 'kilometers' istendiğinde length'i km döner — domain
          // metre kullanıyor (PostGIS geography'nin doğal birimiyle tutarlı).
          totalDistanceM: (summary['length'] as num) * 1000,
          totalDurationS: (summary['time'] as num).toDouble(),
          elevationGainM: await _elevationGain(legs),
        ),
      );
    } on DioException catch (e) {
      return Err(_mapDioException(e));
    } on Object catch (e) {
      return Err(UnknownRoutingFailure(e.toString()));
    }
  }

  String _costing(TravelMode mode) => switch (mode) {
    TravelMode.walk => 'pedestrian',
    TravelMode.bike => 'bicycle',
    TravelMode.scooter => 'motor_scooter',
  };

  // Sprint 1.3 "ağır polyline işlemleri compute() içinde" — uzun/detaylı
  // rotalarda binlerce noktalık bir string'i senkron decode etmek ana
  // thread'i kilitleyebilir. compute() ayrı bir isolate ister; top-level
  // fonksiyon bu yüzden bu sınıfın DIŞINDA (_decodePolylineInIsolate).
  Future<RouteSegment> _toSegment(Map<String, dynamic> leg) async {
    final legSummary = leg['summary'] as Map<String, dynamic>;
    return RouteSegment(
      polyline: await compute(
        _decodePolylineInIsolate,
        leg['shape'] as String,
      ),
      distanceM: (legSummary['length'] as num) * 1000,
      durationS: (legSummary['time'] as num).toDouble(),
      maneuvers: _toManeuvers(leg),
    );
  }

  /// `leg['maneuvers']`'ı `List<Maneuver>`'a çevirir (Sprint 3.1) —
  /// önceden ayrıştırılıp DIŞARIDA BIRAKILAN dizi. Polyline decode'unun
  /// aksine `compute()` isolate'ine gönderilmiyor: binlerce noktalık bir
  /// string'in aksine tipik bir bacaktaki manevra sayısı (birkaç -
  /// birkaç düzine) ana thread'i kilitleyecek kadar ağır değil.
  List<Maneuver> _toManeuvers(Map<String, dynamic> leg) {
    final maneuvers = (leg['maneuvers'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return [
      for (final maneuver in maneuvers)
        Maneuver(
          instruction: maneuver['instruction'] as String,
          type: maneuverTypeFromValhalla(maneuver['type'] as int),
          // Valhalla 'kilometers' istendiğinde 'length' km döner (bkz.
          // route()'taki aynı birim dönüşümü notu).
          distanceM: (maneuver['length'] as num) * 1000,
          durationS: (maneuver['time'] as num).toDouble(),
          streetName: _firstStreetName(maneuver['street_names']),
        ),
    ];
  }

  /// `street_names` Valhalla'da bir sokak/yol boyunca birden fazla isim
  /// taşıyabilen (ör. hem yerel isim hem güzergah numarası) bir dizi ya
  /// da hiç yoksa `null`/boş dizi olabilir. Domain tek bir (nullable)
  /// `streetName` taşıdığından ilk isim alınır — talimat metni
  /// (`instruction`) zaten tüm bağlamı taşıyor, burası sadece ikincil bir
  /// görüntüleme alanı.
  String? _firstStreetName(Object? streetNames) {
    if (streetNames is! List || streetNames.isEmpty) return null;
    return streetNames.first as String;
  }

  /// Her bacağın şeklini Valhalla'nın `/height` servisine gönderip pozitif
  /// yükseklik farklarını toplar. Lokal geliştirme ortamındaki Valhalla
  /// tile setinde yükseklik verisi YOK (gerçek istekle doğrulandı — tüm
  /// örnekler `null` döner); bu durumda `null` döner, `0` DEĞİL — "veri yok"
  /// ile "düz rota" karıştırılmamalı. Üretimde yükseklik tile'ları
  /// eklendiğinde bu metot değişmeden çalışmaya devam eder.
  Future<double?> _elevationGain(List<Map<String, dynamic>> legs) async {
    double gain = 0;
    var hasData = false;

    for (final leg in legs) {
      final Response<Map<String, dynamic>> response;
      try {
        response = await _dio.post<Map<String, dynamic>>(
          '/height',
          data: {'encoded_polyline': leg['shape'], 'range': true},
        );
      } on DioException {
        // Yükseklik en iyi çaba (best-effort) — hesaplama başarısız olursa
        // tüm rota isteğini düşürmek yerine sadece yükseklik verisi eksik
        // kalır.
        continue;
      }

      final samples = (response.data!['range_height'] as List<dynamic>)
          .cast<List<dynamic>>();
      double? previousHeight;
      for (final sample in samples) {
        final height = sample[1] as num?;
        if (height == null) continue;
        hasData = true;
        if (previousHeight != null && height > previousHeight) {
          gain += height - previousHeight;
        }
        previousHeight = height.toDouble();
      }
    }

    return hasData ? gain : null;
  }

  RoutingFailure _mapDioException(DioException e) {
    if (e.response?.statusCode == 400) {
      final body = e.response?.data;
      final message = body is Map ? body['error'] as String? : null;
      return message != null
          ? const NoRouteFound()
          : UnknownRoutingFailure(e.message ?? 'Valhalla 400');
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return const RoutingNetworkUnavailable();
      case DioExceptionType.badResponse:
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.unknown:
        return UnknownRoutingFailure(e.message ?? e.toString());
    }
  }
}

/// Valhalla'nın encoded polyline formatı — Google'ın algoritmasıyla aynı,
/// tek fark hassasiyet: 1e5 değil 1e6 (doğrulandı: gerçek bir rota isteği
/// alınıp elle decode edilerek başlangıç/bitiş noktalarının istenen
/// koordinatlarla eşleştiği teyit edildi). Top-level fonksiyon olarak
/// tanımlı — `compute()` bir instance metodunu isolate'e gönderemez.
List<LatLng> _decodePolylineInIsolate(String encoded) {
  const precisionFactor = 1e6;
  final points = <LatLng>[];
  var index = 0;
  var lat = 0;
  var lng = 0;

  while (index < encoded.length) {
    var shift = 0;
    var result = 0;
    int byte;
    do {
      byte = encoded.codeUnitAt(index) - 63;
      index++;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

    shift = 0;
    result = 0;
    do {
      byte = encoded.codeUnitAt(index) - 63;
      index++;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

    points.add(
      LatLng(latitude: lat / precisionFactor, longitude: lng / precisionFactor),
    );
  }

  return points;
}
