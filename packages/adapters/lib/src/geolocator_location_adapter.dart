import 'package:core/core.dart';
import 'package:geolocator/geolocator.dart';

/// [LocationPort]'un `geolocator` implementasyonu.
final class GeolocatorLocationAdapter implements LocationPort {
  /// [GeolocatorLocationAdapter] oluşturur.
  const GeolocatorLocationAdapter();

  @override
  Future<LocationPermissionStatus> checkPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const LocationServiceDisabled();
    }
    return _toStatus(await Geolocator.checkPermission());
  }

  @override
  Future<LocationPermissionStatus> requestPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const LocationServiceDisabled();
    }
    return _toStatus(await Geolocator.requestPermission());
  }

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<LatLng> getCurrentPosition() async {
    final position = await Geolocator.getCurrentPosition();
    return _toLatLng(position);
  }

  @override
  Stream<LatLng> positionStream() {
    return Geolocator.getPositionStream().map(_toLatLng);
  }

  LatLng _toLatLng(Position position) {
    return LatLng(latitude: position.latitude, longitude: position.longitude);
  }

  LocationPermissionStatus _toStatus(LocationPermission permission) {
    return switch (permission) {
      LocationPermission.whileInUse ||
      LocationPermission.always => const LocationPermissionGranted(),
      LocationPermission.denied ||
      LocationPermission.unableToDetermine => const LocationPermissionDenied(),
      LocationPermission.deniedForever =>
        const LocationPermissionDeniedForever(),
    };
  }
}
