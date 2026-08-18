import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/l10n/app_localizations.dart';

/// [TtsPort]'un somut implementasyonu.
final ttsPortProvider = Provider<TtsPort>((ref) => FlutterTtsAdapter());

/// bkz. [NavigationController]. Aynı anda sadece TEK bir navigasyon aktif
/// olabilir (task tanımı) — `RouteDetailController`'ın aksine (bkz. o
/// dosyanın family notu) burada rota kimliğine göre ayrı örneklere gerek
/// yok, tek global bir controller yeterli.
final navigationControllerProvider =
    NotifierProvider<NavigationController, NavState>(
      NavigationController.new,
    );

/// `packages/core`'daki saf `reduce(NavState, NavEvent)` durum makinesini
/// (bkz. `nav_state.dart`/`nav_event.dart`/`nav_reducer.dart`) gerçek
/// konum ve sesli yönlendirme (TTS) yan etkileriyle besler.
///
/// Bu sınıf HİÇBİR navigasyon MANTIĞI içermez — sadece üç şey yapar:
/// 1. [start] ve [cancel] gibi dışa açık eylemleri ilgili `NavEvent`'e
///    çevirip `reduce`'a besler (`_dispatch`).
/// 2. Navigasyon aktifken `LocationPort.positionStream()`'i dinleyip her
///    konum güncellemesini bir `LocationTick` olarak `_dispatch` eder.
/// 3. Her geçişten sonra, manevra değişti/rota dışına çıkıldı/varılmadı mı
///    diye bakıp uygunsa `TtsPort.speak`'i tetikler (`_speak`) — bkz. o
///    metodun doc'u, TAM OLARAK hangi geçişlerin konuşulduğunu açıklıyor.
final class NavigationController extends Notifier<NavState> {
  StreamSubscription<LatLng>? _positionSubscription;

  @override
  NavState build() {
    ref.onDispose(() {
      unawaited(_positionSubscription?.cancel());
    });
    return const NavIdle();
  }

  /// Navigasyonu [plan] ile başlatır. [plan] bu controller'a ZATEN
  /// hesaplanmış gelir — gerçek `RoutingPort.route` çağrısı çağıranın işi
  /// (ör. rota detay/editör ekranındaki bir "navigasyonu başlat" eylemi);
  /// bu metot sadece durum makinesine besler ve konum dinlemeyi başlatır.
  ///
  /// Task'ın "NavRequested/StartNav dispatch et" ifadesine sadık kalarak
  /// önce `NavRequested` (kısaca `NavPlanning`'e uğrar), hemen ardından
  /// hazır planla `StartNav` gönderilir — `plan` zaten elde olduğundan bu
  /// iki geçiş art arda, aynı senkron adımda gerçekleşir.
  Future<void> start(RoutePlan plan) async {
    await _setTtsLanguageForCurrentLocale();

    _dispatch(const NavRequested());
    _dispatch(StartNav(plan));

    unawaited(_positionSubscription?.cancel());
    _positionSubscription = ref
        .read(locationPortProvider)
        .positionStream()
        .listen((location) {
          _dispatch(LocationTick(location, DateTime.now()));
        });
  }

  /// Navigasyonu iptal eder: konum dinlemeyi durdurur, `NavIdle`'a döner.
  void cancel() {
    unawaited(_positionSubscription?.cancel());
    _positionSubscription = null;
    _dispatch(const NavCancelled());
  }

  void _dispatch(NavEvent event) {
    final previous = state;
    final next = reduce(previous, event);
    state = next;
    unawaited(_speak(previous, next));
  }

  /// Yeni durum [next]'e göre uygunsa `TtsPort.speak`'i tetikler:
  /// - `NavActive`: sıradaki manevra İNDEKSİ [previous]'a göre DEĞİŞTİYSE
  ///   (ilk `NavActive` girişi DAHİL — o zaman `previous` `NavActive`
  ///   değildir, indeks `null` sayılır) yeni manevranın talimatı okunur.
  ///   Aynı plan üzerinde aynı indekste kalan LocationTick'ler (mesafe
  ///   güncellemesi) TEKRAR okutmaz.
  /// - `NavOffRoute`: [previous] ZATEN `NavOffRoute` değilse (yani sapma
  ///   YENİ algılandıysa) bir kez okunur — art arda gelen tick'ler boyunca
  ///   tekrarlanmaz.
  /// - `NavArrived`: [previous] ZATEN `NavArrived` değilse bir kez okunur.
  ///
  /// TTS çağrıları `on Exception catch` ile yutulur — bkz. `TtsPort` dosya
  /// başı doc'u: bir konuşmanın başarısız olması (cihazda dil paketi yok
  /// vb.) navigasyon durum makinesini ASLA etkilememeli.
  Future<void> _speak(NavState previous, NavState next) async {
    final tts = ref.read(ttsPortProvider);
    switch (next) {
      case final NavActive a:
        final maneuvers = flattenManeuvers(a.plan);
        final previousIndex =
            previous is NavActive && identical(previous.plan, a.plan)
            ? previous.currentManeuverIndex
            : null;
        if (previousIndex == a.currentManeuverIndex) return;
        if (a.currentManeuverIndex >= maneuvers.length) return;
        await _speakSafely(tts, maneuvers[a.currentManeuverIndex].instruction);
      case NavOffRoute() when previous is! NavOffRoute:
        await _speakSafely(tts, _l10n().navigationOffRouteMessage);
      case NavArrived() when previous is! NavArrived:
        await _speakSafely(tts, _l10n().navigationArrivedTitle);
      default:
        return;
    }
  }

  Future<void> _speakSafely(TtsPort tts, String text) async {
    try {
      await tts.speak(text);
    } on Exception {
      // Best-effort — bkz. _speak doc'u.
    }
  }

  Future<void> _setTtsLanguageForCurrentLocale() async {
    try {
      await ref.read(ttsPortProvider).setLanguage(_ttsLanguageCode());
    } on Exception {
      // Best-effort — bkz. _speak doc'u.
    }
  }

  AppLocalizations _l10n() => lookupAppLocalizations(_resolveLocale());

  String _ttsLanguageCode() => switch (_resolveLocale().languageCode) {
    'tr' => 'tr-TR',
    _ => 'en-US',
  };
}

/// `plan.segments`'teki tüm manevraları, bacak sırasına göre tek bir
/// düzleştirilmiş listede toplar — `packages/core`'daki `nav_reducer.dart`
/// içindeki AYNI ADI TAŞIYAN (ama private) yardımcıyla birebir aynı mantık;
/// o dosya bilerek dışa açmadığından (saf çekirdek paketin kendi iç detayı)
/// burada, sunum katmanının da ihtiyaç duyduğu tek bir yerde tekrarlanıyor
/// (bkz. `navigation_screen.dart`'ın da bunu kullanması).
List<Maneuver> flattenManeuvers(RoutePlan plan) => [
  for (final segment in plan.segments) ...segment.maneuvers,
];

/// Cihazın mevcut dilini, uygulamanın desteklediği diller kümesine göre
/// çözer — `main.dart`'ın `localeResolutionCallback`'iyle AYNI mantık
/// (kasıtlı tekrar: o callback `MaterialApp.router`'ın kurulumuna gömülü,
/// buradan çağrılamaz). Basit tutuluyor (task notu): navigasyon ortasında
/// canlı dil değişikliğine reaktif DEĞİL, sadece `start` çağrıldığı anda
/// bir kez çözülür.
Locale _resolveLocale() {
  final device = WidgetsBinding.instance.platformDispatcher.locale;
  final isSupported = AppLocalizations.supportedLocales.any(
    (locale) => locale.languageCode == device.languageCode,
  );
  return isSupported ? Locale(device.languageCode) : const Locale('en');
}
