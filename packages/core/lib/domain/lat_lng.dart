import 'package:meta/meta.dart';

/// Enlem/boylam çifti. MapLibre'nin veya geolocator'ın kendi `LatLng`
/// tiplerini domain katmanına sızdırmamak için var.
@immutable
final class LatLng {
  /// [LatLng] oluşturur.
  const LatLng({required this.latitude, required this.longitude});

  /// Enlem, derece cinsinden (-90..90).
  final double latitude;

  /// Boylam, derece cinsinden (-180..180).
  final double longitude;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LatLng &&
        other.latitude == latitude &&
        other.longitude == longitude;
  }

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'LatLng($latitude, $longitude)';
}
