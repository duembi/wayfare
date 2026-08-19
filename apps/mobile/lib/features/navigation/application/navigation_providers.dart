import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/features/route_editor/application/route_editor_providers.dart';
import 'package:routes/l10n/app_localizations.dart';
import 'package:uuid/uuid.dart';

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
/// Bu sınıf HİÇBİR navigasyon MANTIĞI içermez — sadece dört şey yapar:
/// 1. [start] ve [cancel] gibi dışa açık eylemleri ilgili `NavEvent`'e
///    çevirip `reduce`'a besler (`_dispatch`).
/// 2. Navigasyon aktifken `LocationPort.positionStream()`'i dinleyip her
///    konum güncellemesini bir `LocationTick` olarak `_dispatch` eder.
/// 3. Her geçişten sonra, manevra değişti/rota dışına çıkıldı/varılmadı mı
///    diye bakıp uygunsa `TtsPort.speak`'i tetikler (`_speak`) — bkz. o
///    metodun doc'u, TAM OLARAK hangi geçişlerin konuşulduğunu açıklıyor.
/// 4. `NavRerouting`'e YENİ girildiğinde `RoutingPort.route`'u gerçekten
///    çağırır (`_reroute`) — `packages/core`'un saf `reduce`'u bunu
///    KASITLI OLARAK yapmaz (bkz. `nav_state.dart`'taki `NavRerouting`
///    doc'u), bu controller o "gelecekteki Riverpod controller"ın ta
///    kendisi.
final class NavigationController extends Notifier<NavState> {
  StreamSubscription<LatLng>? _positionSubscription;
  final Uuid _uuid = const Uuid();

  /// [start]'ta hatırlanan ulaşım modu — bir reroute isteği aynı costing'i
  /// kullanmalı (yürüyüş rotası bisiklet rotasına sıçramamalı).
  TravelMode? _mode;

  /// [start]'ta `plan.segments`'in sınırlarından türetilen ORİJİNAL
  /// waypoint listesi (başlangıç DAHİL, her segmentin bitişi sırayla) —
  /// bir reroute isteği artık SADECE nihai varışa değil, bu listedeki TÜM
  /// ara-noktalara (via-waypoint) uğruyor (bkz. [_reroute] doc'u).
  /// `RoutePlan.segments`'in kendi doc'u gereği ("Ardışık waypoint çiftleri
  /// arasındaki... bacaklar") `n` waypoint için `n - 1` segment gelir,
  /// yani liste `[segments.first.polyline.first, for (s in segments)
  /// s.polyline.last]` ile TAM OLARAK yeniden kurulabilir — `start()`'ın
  /// imzasına ayrı bir waypoint parametresi eklemeye GEREK YOK.
  List<LatLng>? _waypoints;

  /// En son işlenen `LocationTick`'in konumu — bir reroute isteğinin YENİ
  /// başlangıcı bu olmalı (GÜNCEL konum), `NavRerouting`'in kendisi bir
  /// konum taşımadığından (bkz. `nav_state.dart`) başka bir yerden
  /// okunamaz.
  LatLng? _lastLocation;

  /// Aynı anda birden fazla `RoutingPort.route` isteği uçuşmasın diye —
  /// bir reroute sürerken art arda gelen `LocationTick`'ler (teorik
  /// olarak `reduce`'un `NavRerouting` + `LocationTick`'i no-op
  /// bırakmasıyla zaten engellenir, ama bu bayrak `reduce`'un iç
  /// detayına bağımlı olmadan da aynı garantiyi verir) yeni bir istek
  /// TETİKLEMEZ.
  bool _rerouteInFlight = false;

  @override
  NavState build() {
    ref.onDispose(() {
      unawaited(_positionSubscription?.cancel());
    });
    return const NavIdle();
  }

  /// Navigasyonu [plan] ile başlatır. [plan] bu controller'a ZATEN
  /// hesaplanmış gelir — gerçek `RoutingPort.route` çağrısı çağıranın işi
  /// (ör. rota editörü ekranındaki "navigasyona başla" eylemi); bu metot
  /// sadece durum makinesine besler ve konum dinlemeyi başlatır.
  ///
  /// [mode] ve [plan]'ın orijinal waypoint listesi bir reroute ihtiyacı
  /// için saklanır (bkz. [_mode]/[_waypoints] doc'ları) — `reduce`'un
  /// `NavRerouting`'e geçişi tetiklediği an bunlar olmadan yeni bir
  /// `RoutingPort.route` isteği kurulamaz.
  ///
  /// Task'ın "NavRequested/StartNav dispatch et" ifadesine sadık kalarak
  /// önce `NavRequested` (kısaca `NavPlanning`'e uğrar), hemen ardından
  /// hazır planla `StartNav` gönderilir — `plan` zaten elde olduğundan bu
  /// iki geçiş art arda, aynı senkron adımda gerçekleşir.
  Future<void> start(RoutePlan plan, {required TravelMode mode}) async {
    await _setTtsLanguageForCurrentLocale();

    _mode = mode;
    _waypoints =
        plan.segments.isEmpty ||
            plan.segments.any((segment) => segment.polyline.isEmpty)
        ? null
        : [
            plan.segments.first.polyline.first,
            for (final segment in plan.segments) segment.polyline.last,
          ];
    _lastLocation = null;
    _rerouteInFlight = false;

    _dispatch(const NavRequested());
    _dispatch(StartNav(plan));

    unawaited(_positionSubscription?.cancel());
    _positionSubscription = ref
        .read(locationPortProvider)
        .positionStream()
        .listen((location) {
          _lastLocation = location;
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
    if (next is NavRerouting && previous is! NavRerouting) {
      unawaited(_reroute());
    }
  }

  /// `NavRerouting`'e YENİ girildiğinde tetiklenir — [_lastLocation]'ı
  /// yeni başlangıç, [_waypoints]'teki orijinal ARA-noktaları (varsa) ve
  /// nihai varışı sırayla hedef olarak kullanıp `RoutingPort.route`'u
  /// çağırır. Örn. A -> B -> C planında rota dışına çıkılırsa istek
  /// `[güncel konum, B, C]` olur — SADECE `[güncel konum, C]` değil, B
  /// ATLANMAZ.
  ///
  /// BİLİNEN SINIRLAMA: [_waypoints]'teki hangi ara-noktaların GERÇEKTEN
  /// zaten geçildiği (ör. yukarıdaki örnekte B'ye ÇOKTAN uğranmışsa)
  /// izlenmiyor — TÜM orijinal ara-noktalar her reroute'ta tekrar isteğe
  /// eklenir. Valhalla zaten en yakın olanı öne alacağından pratikte
  /// zararsız (worst case: geçilmiş bir ara-noktaya küçük bir "uğrama"),
  /// ama "hangi waypoint'ler hâlâ önümüzde" takibi (ilerleme bazlı budama)
  /// bu görevin kapsamı dışında bırakıldı — reroute nadiren tetiklenir ve
  /// mevcut basit çözüm "waypoint tamamen atlanıyor" hatasından çok daha
  /// iyi.
  ///
  /// Başarılı olursa `RouteRecalculated` dispatch edilir (`reduce`
  /// `NavRerouting` -> yeni `NavActive`'e geçirir). Başarısız olursa
  /// KULLANICI TTS ile bilgilendirilir ama durum `NavRerouting`'de
  /// kalır — BİLİNEN SINIRLAMA: `reduce`'ta `(NavRerouting, LocationTick)`
  /// case'i tanımlı değil (joker `_ => state`'e düşer), yani bir sonraki
  /// tick bu metodu OTOMATİK tekrar tetiklemez ([_dispatch]'teki tetikleyici
  /// koşul `previous is! NavRerouting` gerektiriyor, ama zaten
  /// `NavRerouting`deyken gelen tick'ler durumu DEĞİŞTİRMİYOR). Kullanıcının
  /// tekrar denemesi için (Faz 3'ün bir sonraki sprint'i) ya rota dışı
  /// algısının kendisini yeniden tetikleyecek bir mekanizma ya da elle bir
  /// "tekrar dene" eylemi gerekir — burada icat edilmedi (kapsam dışı, bkz.
  /// görev raporu), otomatik bir yeniden deneme döngüsü YAZILMADI çünkü bu
  /// başarısız bir ağ isteğini limitsiz tekrarlayıp Valhalla'yı
  /// zorlayabilirdi.
  Future<void> _reroute() async {
    if (_rerouteInFlight) return;

    final origin = _lastLocation;
    final waypoints = _waypoints;
    final mode = _mode;
    if (origin == null ||
        waypoints == null ||
        waypoints.length < 2 ||
        mode == null) {
      // Teorik olarak olmamalı — start() üçünü de ilk LocationTick'ten
      // önce doldurur. Yine de sessizce çökmek yerine kullanıcıyı
      // bilgilendir.
      await _speakSafely(
        ref.read(ttsPortProvider),
        _l10n().navigationRerouteFailedMessage,
      );
      return;
    }

    _rerouteInFlight = true;
    try {
      final result = await ref
          .read(routingPortProvider)
          .route(
            waypoints: [
              Waypoint(id: _uuid.v4(), location: origin),
              // İlk eleman ORİJİNAL başlangıç noktasıydı — güncel konum
              // onun YERİNİ aldığından atlanır, kalan tüm ara-nokta +
              // nihai varış sırayla eklenir (bkz. metot doc'u).
              for (final waypoint in waypoints.skip(1))
                Waypoint(id: _uuid.v4(), location: waypoint),
            ],
            mode: mode,
          );
      result.when(
        ok: (plan) => _dispatch(RouteRecalculated(plan)),
        err: (_) => unawaited(
          _speakSafely(
            ref.read(ttsPortProvider),
            _l10n().navigationRerouteFailedMessage,
          ),
        ),
      );
    } finally {
      _rerouteInFlight = false;
    }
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
