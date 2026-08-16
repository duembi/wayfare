import 'dart:math' as math;

import 'package:core/domain/lat_lng.dart';

const double _earthRadiusM = 6371000;

/// İki nokta arasındaki büyük daire (great-circle) mesafesi, metre —
/// Haversine formülü. Rota editöründe "uzun basılan nokta hangi waypoint'e
/// yakın?" sorusunu yanıtlamak için kullanılır; PostGIS'in kendi
/// `ST_Distance`'ı sunucu tarafında zaten var, bu sadece istemci tarafı bir
/// yakınlık kontrolü.
double distanceMeters(LatLng a, LatLng b) {
  final lat1 = a.latitude * math.pi / 180;
  final lat2 = b.latitude * math.pi / 180;
  final deltaLat = (b.latitude - a.latitude) * math.pi / 180;
  final deltaLon = (b.longitude - a.longitude) * math.pi / 180;

  final h =
      math.sin(deltaLat / 2) * math.sin(deltaLat / 2) +
      math.cos(lat1) *
          math.cos(lat2) *
          math.sin(deltaLon / 2) *
          math.sin(deltaLon / 2);
  final c = 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));

  return _earthRadiusM * c;
}
