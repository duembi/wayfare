import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/route_editor/application/route_editor_providers.dart';
import 'package:routes/l10n/app_localizations.dart';
import 'package:uuid/uuid.dart';

/// [TtsPort]'un somut implementasyonu.
final ttsPortProvider = Provider<TtsPort>((ref) => FlutterTtsAdapter());

/// `NavRerouting`'de bir `_reroute()` denemesi BAŞARISIZ olduktan sonra,
/// bir SONRAKİ `LocationTick`'in tekrar deneme tetikleyip
/// tetiklemeyeceğine karar vermek için kullanılan eşik.
///
/// `packages/core/lib/logic/nav_reducer.dart`'taki `kRerouteThreshold`
/// (10 sn, rota dışı kalmanın `NavRerouting`'e geçmesi için) İLE AYNI
/// sabit DEĞİL — burası, zaten BAŞARISIZ olmuş bir ağ isteğinin ne sıklıkla
/// tekrarlanacağını sınırlıyor (bkz. `docs/backlog.md`'deki "sürekli ağ
/// hatasında Valhalla'yı sınırsız dövmemek" kaygısı). 15 sn seçildi:
/// `kRerouteThreshold`'dan biraz daha uzun tutuldu ki art arda başarısız
/// olan bir ağ isteği (ki kendisi de saniyeler sürebilir) tick başına
/// gereksiz yere tekrar tekrar denenmesin — yine de kullanıcıyı uzun süre
/// (dakikalarca) `NavRerouting`'de TAKILI bırakmayacak kadar kısa. Ayrı bir
/// deneme SAYISI sınırı bilerek eklenmedi: bu eşik zaten ardışık
/// denemeler arasına bir bekleme koyduğundan, tick-başına dövme riski
/// olmadan doğal bir hız sınırlaması sağlıyor.
const Duration kRerouteRetryThreshold = Duration(seconds: 15);

/// [BackgroundLocationPort]'un somut implementasyonu.
///
/// `NavigationController.start()` artık `LocationPort` yerine BUNU
/// dinliyor (bkz. [NavigationController.start] doc'u) — port kendi
/// başına, "her zaman" izni yoksa foreground-only'e sessizce düşen bir
/// fallback taşıdığından (bkz. `background_location_port.dart` dosya başı
/// doc'u), bu değişim mevcut foreground-only davranışı BOZMUYOR, sadece
/// "her zaman" izni VARSA arka planda da devam etme YETENEĞİ ekliyor.
final backgroundLocationPortProvider = Provider<BackgroundLocationPort>(
  (ref) => const GeolocatorBackgroundLocationAdapter(),
);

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

  /// En son bir `_reroute()` denemesinin TETİKLENDİĞİ `LocationTick`'in
  /// zaman damgası (`NavRerouting`'e YENİ girişte VEYA bir sonraki
  /// yeniden deneme tetiklendiğinde güncellenir) — `null` sadece hiç
  /// deneme yapılmadıysa ya da girişi tetikleyen olay bir `LocationTick`
  /// değilse (bkz. `_dispatch` doc'u). Bir sonraki `LocationTick`'in
  /// yeniden deneme eşiğini ([kRerouteRetryThreshold]) aşıp aşmadığını
  /// hesaplamak için kullanılır — `DateTime.now()` DEĞİL, HER ZAMAN
  /// `LocationTick.timestamp` üzerinden (bkz. `nav_reducer.dart`'ın
  /// "DateTime.now() YOK" prensibi, bu controller'da da uygulanıyor).
  DateTime? _lastRerouteAttemptAt;

  /// Sadece testler için görünür — [_lastRerouteAttemptAt]'i zorla ayarlar.
  /// `navigation_controller_test.dart`'taki `forceOffRoute`'un
  /// `NavOffRoute.lastTickAt`'i doğrudan geçmişe alma TEKNİĞİYLE AYNI amaç:
  /// [kRerouteRetryThreshold]'ı testte GERÇEKTEN saniyelerce beklemeden
  /// aştırmak (`_lastRerouteAttemptAt` `NavOffRoute.lastTickAt`'in aksine
  /// PUBLIC `state`'in bir parçası olmadığından `controller().state = ...`
  /// ile ayarlanamaz, bu yüzden ayrı bir test-only setter gerekli).
  @visibleForTesting
  DateTime? get lastRerouteAttemptAt => _lastRerouteAttemptAt;

  @visibleForTesting
  set lastRerouteAttemptAt(DateTime? value) => _lastRerouteAttemptAt = value;

  /// Her `LocationTick`'in zaman damgasını üretmek için kullanılan saat —
  /// varsayılan `DateTime.now`. `reduce()`'un kendisi saf kalır (bkz.
  /// `nav_reducer.dart` dosya başı doc'u, "DateTime.now() YOK"), ama BU
  /// controller gerçek `positionStream()` tick'lerine gerçek zaman damgası
  /// eklemek ZORUNDA (satır aşağıdaki `start()`'a bkz.) — testlerde
  /// `kRerouteThreshold`'ın (10 sn, `NavOffRoute` -> `NavRerouting`) GERÇEK
  /// zaman geçmeden, controller'ın kendi `positionStream()` akışı üzerinden
  /// (state'i elle `forceOffRoute` ile ayarlamadan) organik olarak
  /// tetiklenebilmesi için bu saat testten değiştirilebilir olmalı.
  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  /// [start]'tan itibaren, her `LocationTick`'te biriktirilen GERÇEK GPS
  /// izi (Faz 3 "iz kaydı") — bkz. [recordedTrack]. Bu, saf `reduce`'un
  /// `NavState`'inin BİR PARÇASI DEĞİL bilerek: kayıt "kullanıcı GERÇEKTE
  /// nereden geçti" sorusuna cevap verir, durum makinesi ise "şu an
  /// planlanan rotaya göre NEREDEYİZ" sorusuna — ikisi farklı
  /// kaygılar, biri saf çekirdeğin (test edilebilirlik/exhaustive switch)
  /// işi değil, bu controller'ın (yan etki biriktirme) işi.
  final List<TrackPoint> _track = [];

  /// En son bir `NavActive`/`NavOffRoute`/`NavRerouting` durumunda görülen
  /// plan — `NavArrived`'ın kendisi bir `RoutePlan` TAŞIMADIĞINDAN (sadece
  /// `NavCompletionSummary`, bkz. `nav_state.dart`), varış sonrası
  /// [onRouteFraction] hesaplayabilmek için ayrıca saklanır. Bkz.
  /// [_rememberPlanIfPresent].
  RoutePlan? _lastPlan;

  @override
  NavState build() {
    ref.onDispose(() {
      unawaited(_positionSubscription?.cancel());
    });
    return const NavIdle();
  }

  /// [start]'tan bu yana biriktirilen GPS izi — GPX dışa aktarma
  /// (`writeGpxTrack`) ve varış özetindeki "rotanın %X'ini takip ettin"
  /// (`onRouteFraction`) hesabı için `NavigationScreen` tarafından okunur.
  /// Değişmez bir kopya döner (çağıran taraf iç listeyi kazayla
  /// mutasyona uğratamaz).
  List<TrackPoint> get recordedTrack => List.unmodifiable(_track);

  /// Bkz. [_lastPlan] doc'u — `null` sadece hiç `start` çağrılmadıysa.
  RoutePlan? get currentPlan => _lastPlan;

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
  ///
  /// Konum kaynağı artık [backgroundLocationPortProvider]
  /// (`BackgroundLocationPort`) — `LocationPort` DEĞİL. Başlamadan önce
  /// "her zaman" izni best-effort istenir (`requestPermission`); ama bu
  /// çağrı reddedilse, kullanıcı hiç cevap vermese ya da platform bir
  /// exception fırlatsa DAHİ navigasyonun başlamasını ENGELLEMEZ —
  /// `positionStream()` KENDİ İÇİNDE izin durumuna göre foreground-only
  /// fallback'e düşer (bkz. `background_location_port.dart` dosya başı
  /// doc'u, "ASLA hata fırlatmaz/stream'i kapatmaz"), bu yüzden
  /// `requestPermission`'ın sonucu burada hiç OKUNMUYOR bile — tek amacı
  /// OS'un "her zaman" diyaloğunu (varsa) TETİKLEMEK, `positionStream()`
  /// zaten çağrıldığı an mevcut izne göre kendiliğinden doğru moda geçer.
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
    _lastRerouteAttemptAt = null;
    _track.clear();
    _lastPlan = plan;

    _dispatch(const NavRequested());
    _dispatch(StartNav(plan));

    final backgroundLocation = ref.read(backgroundLocationPortProvider);
    try {
      await backgroundLocation.requestPermission();
    } on Exception {
      // Best-effort — bkz. yukarıdaki doc: `positionStream()`'in kendi
      // fallback'i bu red/hata durumunda zaten devreye girer.
    }

    unawaited(_positionSubscription?.cancel());
    _positionSubscription = backgroundLocation.positionStream().listen((
      location,
    ) {
      final timestamp = clock();
      _lastLocation = location;
      // Varışa ULAŞILDIKTAN sonra gelen tick'ler kayda eklenmez — "iz
      // kaydı" görev tanımı gereği start()'tan cancel()/varışa kadar
      // sürer, sonrasındaki örnekler zaten planlanan rotayla
      // ilişkilendirilemez (kullanıcı muhtemelen yerinden ayrılıyordur).
      if (state is! NavArrived) {
        _track.add(TrackPoint(location: location, timestamp: timestamp));
      }
      _dispatch(LocationTick(location, timestamp));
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
    _rememberPlanIfPresent(next);
    unawaited(_speak(previous, next));
    if (next is! NavRerouting) return;
    if (previous is! NavRerouting) {
      // NavRerouting'e YENİ giriş — mevcut davranış.
      _lastRerouteAttemptAt = event is LocationTick ? event.timestamp : null;
      unawaited(_reroute());
      return;
    }
    // Hâlâ NavRerouting'deyiz — `reduce`'un `(NavRerouting, LocationTick)`
    // case'i joker olduğundan bu, [_reroute]'un BAŞARISIZ olduğu bir
    // önceki denemeden sonra gelen bir tick anlamına gelir (bkz. o
    // metodun doc'u). `_rerouteInFlight` hâlâ true'ysa (önceki deneme
    // devam ediyor) DOKUNMA — bitince zaten ya `NavActive`'e geçilir ya
    // da bir sonraki tick burayı tekrar değerlendirir.
    if (_rerouteInFlight || event is! LocationTick) return;
    final lastAttempt = _lastRerouteAttemptAt;
    if (lastAttempt != null &&
        event.timestamp.difference(lastAttempt) < kRerouteRetryThreshold) {
      return;
    }
    _lastRerouteAttemptAt = event.timestamp;
    unawaited(_reroute());
  }

  /// [_lastPlan]'ı [state]'in taşıdığı plana günceller — bir reroute
  /// [_reroute]'un `RouteRecalculated` ile YENİ bir plana geçmesi de
  /// dahil. `NavArrived`'ın kendisi plan taşımadığından (`_ => null`)
  /// bilerek DOKUNMAZ — varış sonrası [currentPlan] varıştan HEMEN önceki
  /// planda kalmalı, sıfırlanmamalı.
  void _rememberPlanIfPresent(NavState state) {
    final plan = switch (state) {
      final NavActive a => a.plan,
      final NavOffRoute o => o.plan,
      final NavRerouting r => r.stale,
      _ => null,
    };
    if (plan != null) _lastPlan = plan;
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
  /// KULLANICI TTS ile bilgilendirilir ve durum `NavRerouting`'de kalır —
  /// `reduce`'ta `(NavRerouting, LocationTick)` case'i TANIMLI DEĞİL (joker
  /// `_ => state`'e düşer, bkz. `nav_reducer.dart`), yani bu metodun
  /// KENDİSİ bir sonraki `LocationTick`'i otomatik tekrar tetiklemez.
  /// Yeniden deneme mantığı BİLEREK bu saf çekirdeğe değil [_dispatch]'e
  /// kondu: [_dispatch], durum hâlâ `NavRerouting`deyken gelen her
  /// `LocationTick`'te, [_lastRerouteAttemptAt]'ten bu yana
  /// [kRerouteRetryThreshold] kadar zaman geçtiyse bu metodu TEKRAR çağırır
  /// (bkz. o metodun doc'u) — sınırsız bir döngü DEĞİL, ardışık denemeler
  /// arasına bir bekleme eşiği koyduğundan tick-başına Valhalla'yı dövme
  /// riski yok.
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
