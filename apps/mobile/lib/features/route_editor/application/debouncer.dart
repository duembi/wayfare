import 'dart:async';

/// Ardışık çağrıları geciktirir, sadece sessizliğin ardından SONUNCUSUNU
/// çalıştırır — sürükleme sırasında her frame'de Valhalla'ya istek atmamak
/// için (Sprint 1.3: "Valhalla çağrıları debounce'lu").
final class Debouncer {
  /// [delay] kadar sessizlik sonrası tetiklenen bir debouncer oluşturur.
  Debouncer(this.delay);

  /// Son çağrıdan bu kadar süre geçmeden yeni bir çağrı gelirse zamanlayıcı
  /// sıfırlanır.
  final Duration delay;

  Timer? _timer;

  /// [action]'ı [delay] sonra çalıştırmak üzere zamanlar; bu çağrıdan önce
  /// bekleyen bir zamanlayıcı varsa iptal edilir (sadece sonuncusu çalışır).
  void call(void Function() action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  /// Bekleyen bir çağrı varsa iptal eder, hiçbir şey çalıştırmaz.
  void cancel() => _timer?.cancel();

  /// Zamanlayıcı kaynaklarını serbest bırakır.
  void dispose() => _timer?.cancel();
}
