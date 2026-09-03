import 'dart:async';

import 'package:routes/features/route_editor/application/debouncer.dart';

/// [Debouncer]'a enjekte edilen, GERÇEK bir [Timer] hiç yaratmayan bir
/// [TimerFactory] — bekleyen çağrıyı ancak [fire] senkron olarak
/// çağrıldığında çalıştırır. Böylece `Debouncer`'ın "sadece sonuncusu
/// çalışır" mantığı, iki mutasyon arasında GERÇEK zamanın (CI'da OS
/// zamanlama gecikmesiyle) ne kadar ilerlediğine hiç bağlı olmadan test
/// edilebilir (bkz. docs/backlog.md'deki route_editor_controller_test.dart
/// flakiness kaydı).
final class ManualTimerFactory {
  void Function()? _pendingCallback;
  _FakeTimer? _pendingTimer;

  /// [Debouncer]'a `createTimer:` olarak geçilecek fabrika fonksiyonu.
  Timer call(Duration duration, void Function() callback) {
    final timer = _FakeTimer();
    _pendingCallback = callback;
    _pendingTimer = timer;
    return timer;
  }

  /// Bekleyen bir çağrı varsa (ve `Debouncer.cancel()`/`dispose()` ile
  /// iptal edilmediyse) onu hemen, senkron olarak çalıştırır. Bekleyen
  /// çağrı yoksa hiçbir şey yapmaz.
  void fire() {
    final callback = _pendingCallback;
    final timer = _pendingTimer;
    _pendingCallback = null;
    _pendingTimer = null;
    if (timer != null && timer.isActive) {
      callback?.call();
    }
  }
}

final class _FakeTimer implements Timer {
  bool _active = true;

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;
}
