import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core/core.dart';

/// [ConnectivityPort]'un `connectivity_plus` implementasyonu.
final class ConnectivityAdapter implements ConnectivityPort {
  /// Verilen [Connectivity] örneğiyle çalışan bir adapter oluşturur.
  ConnectivityAdapter([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Future<bool> isConnected() async {
    final results = await _connectivity.checkConnectivity();
    return _hasConnection(results);
  }

  @override
  Stream<bool> onConnectivityChanged() {
    return _connectivity.onConnectivityChanged.map(_hasConnection);
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((result) => result != ConnectivityResult.none);
  }
}
