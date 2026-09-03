import 'dart:async';

/// [Timer]'ı nasıl oluşturacağını belirler — varsayılan gerçek `Timer.new`,
/// testler gerçek saat dilimine bağımlı kalmadan (dolayısıyla CI'da yüklü
/// bir runner'ın senkron ifadeler ARASINDA bile gerçek zamanı ilerletip
/// zamanlayıcıyı erken ateşleyebilmesi riski olmadan) [Debouncer.call]'ı
/// senkron ve deterministik biçimde tetikleyebilsin diye enjekte edilebilir
/// (bkz. docs/backlog.md'deki route_editor_controller_test.dart flakiness
/// kaydı — sabit bir bekleme payını büyütmek YETERSİZ kalmıştı, çünkü sorun
/// "toplam bekleme süresi" değil, ardışık senkron mutasyonlar ARASINDA
/// gerçek zamanın (OS zamanlama gecikmesiyle) debounce süresini aşabilmesiydi).
/// `@visibleForTesting` DEĞİL — üretim kodu da bu seam'i
/// `routeEditorTimerFactoryProvider` üzerinden okur, sadece varsayılan
/// implementasyonu (gerçek `Timer.new`) test'te sahteyle değişir.
typedef TimerFactory =
    Timer Function(Duration duration, void Function() callback);

/// Ardışık çağrıları geciktirir, sadece sessizliğin ardından SONUNCUSUNU
/// çalıştırır — sürükleme sırasında her frame'de Valhalla'ya istek atmamak
/// için (Sprint 1.3: "Valhalla çağrıları debounce'lu").
final class Debouncer {
  /// [delay] kadar sessizlik sonrası tetiklenen bir debouncer oluşturur.
  Debouncer(this.delay, {this.createTimer = Timer.new});

  /// Son çağrıdan bu kadar süre geçmeden yeni bir çağrı gelirse zamanlayıcı
  /// sıfırlanır.
  final Duration delay;

  /// bkz. [TimerFactory] doc'u.
  final TimerFactory createTimer;

  Timer? _timer;

  /// [action]'ı [delay] sonra çalıştırmak üzere zamanlar; bu çağrıdan önce
  /// bekleyen bir zamanlayıcı varsa iptal edilir (sadece sonuncusu çalışır).
  void call(void Function() action) {
    _timer?.cancel();
    _timer = createTimer(delay, action);
  }

  /// Bekleyen bir çağrı varsa iptal eder, hiçbir şey çalıştırmaz.
  void cancel() => _timer?.cancel();

  /// Zamanlayıcı kaynaklarını serbest bırakır.
  void dispose() => _timer?.cancel();
}
