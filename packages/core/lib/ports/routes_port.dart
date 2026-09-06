import 'package:core/domain/domain.dart';

/// Keşif listesi + rota detayı + profil rota listesi için sorgulama portu
/// (Sprint 2.1-2.3) — `packages/adapters`'daki somut implementasyon
/// (bugün Supabase) bunun arkasında değişebilir.
abstract interface class RoutesPort {
  /// Verilen konuma yakın, yayınlanmış rotaları — opsiyonel mod/kategori
  /// filtreleriyle — hotness sırasına göre döndürür.
  ///
  /// [radiusM] arama yarıçapı (metre) — backlog: "discover_routes sabit
  /// 15km arama yarıçapı"; varsayılan, `discover_routes` RPC'sinin kendi
  /// varsayılanıyla (`0007_discover_routes_keyset.sql`'deki `p_radius_m`)
  /// aynı.
  ///
  /// [cursor] keyset (cursor tabanlı) sayfalama içindir — backlog:
  /// "discover_routes basit LIMIT/OFFSET sayfalama kullanıyor". `null`
  /// İLK sayfayı ister; sonraki sayfalar için çağıran taraf ÖNCEKİ
  /// sonucun SON öğesinden `DiscoverRoutesCursor.fromLast` ile kurduğu
  /// imleci geçirir. Bir OFFSET SAYISI kabul ETMEZ artık — Postgres'in
  /// atlanan satırları hâlâ tarayıp atması gerekmiyor, sorgu doğrudan
  /// imlecin GÖSTERDİĞİ satırdan devam ediyor (bkz. RPC'nin kendi doc'u).
  Future<Result<List<RouteSummary>, RoutesFailure>> discoverRoutes({
    required LatLng near,
    TravelMode? mode,
    Set<RouteCategory> categories = const {},
    double radiusM = 15000,
    int limit = 20,
    DiscoverRoutesCursor? cursor,
  });

  /// Tek bir rotanın detay ekranı için tam alan setini döndürür (Sprint
  /// 2.2). Rota bulunamazsa veya erişilemezse (RLS — başkasının taslağı)
  /// [RouteNotFound] döner.
  Future<Result<RouteDetail, RoutesFailure>> getRouteDetail({
    required String routeId,
  });

  /// Verilen kullanıcının rotalarını, en yeniden en eskiye döner (Sprint
  /// 2.3, profil ekranı). RLS zaten doğru görünürlüğü sağlıyor —
  /// [userId] çağıranın kendisiyse taslaklar DAHİL, başkasıysa sadece
  /// yayınlanmışlar (bkz. `routes_select_published_or_own` politikası,
  /// `0003_routes.sql`) — bu metot ayrıca filtre uygulamıyor, sadece
  /// `creator_id`'ye göre sorguluyor.
  ///
  /// [cursor] keyset (cursor tabanlı) sayfalama içindir — backlog:
  /// "Profildeki rota listesi sayfalanmıyor" (`discoverRoutes`'un AYNI
  /// gerekçeli notu). `null` İLK sayfayı ister; sonraki sayfalar için
  /// çağıran taraf ÖNCEKİ sonucun SON öğesinden
  /// `UserRoutesCursor.fromLast` ile kurduğu imleci geçirir.
  Future<Result<List<RouteListItem>, RoutesFailure>> getUserRoutes({
    required String userId,
    int limit = 20,
    UserRoutesCursor? cursor,
  });

  /// Bir rota detay ekranı açıldığında GÖRÜNTÜLENME sayacını artırır —
  /// backlog: "hotness'ın TAM formülü uygulanmadı", `wilson_lower_bound`
  /// (bkz. `0008_route_view_count.sql`) girdisi olan `view_count`'u
  /// besler. Bilinçli olarak BASİT: aynı kullanıcının tekrar açması ayrı
  /// sayılıyor (dedup/rate-limit yok, gerçek bir kötüye kullanım
  /// GÖRÜLMEDEN eklenmedi). Sadece YAYINLANMIŞ bir rota için anlamlıdır
  /// (RPC bunu kendi içinde zaten filtreler) — bu yüzden çağıran taraf
  /// sonucu genelde İZLEMEZ (fire-and-forget), `Result` sadece test
  /// edilebilirlik için döner.
  Future<Result<void, RoutesFailure>> recordRouteView({
    required String routeId,
  });

  /// Faz 4, Sprint 4.2 — çağıranın TAKİP ETTİĞİ kullanıcıların
  /// yayınladığı rotaları, en yeniden en eskiye döner (`get_following_
  /// feed` RPC'si, bkz. `0012_following_feed.sql`). `discoverRoutes`'un
  /// AKSİNE bu bir keşif/sıralama sorgusu DEĞİL — kronolojik bir akış,
  /// kişiselleştirme skoru burada anlamsız (zaten sadece takip
  /// edilenler). [near] SADECE `RouteSummaryCard`'ın gösterdiği "uzaklık"
  /// metriğini hesaplamak için, filtreleme amaçlı değil.
  ///
  /// [cursor] `UserRoutesCursor` — feed'in sıralaması da `getUserRoutes`
  /// gibi `created_at desc, id desc` olduğundan AYNI (created_at + id)
  /// imleç tipi tekrar kullanılıyor, üçüncü bir cursor tipi icat
  /// edilmedi.
  Future<Result<List<RouteSummary>, RoutesFailure>> getFollowingFeed({
    required LatLng near,
    int limit = 20,
    UserRoutesCursor? cursor,
  });

  /// Faz 4, Sprint 4.3 — bir rotanın fotoğraflarını, galeri sırasına göre
  /// döner. RLS zaten doğru görünürlüğü sağlıyor (bkz.
  /// `route_media_select_visible`, `0013_route_media.sql`) — [routeId]
  /// yayınlanmışsa herkes, taslaksa sadece sahibi görür.
  Future<Result<List<RouteMedia>, RoutesFailure>> getRouteMedia({
    required String routeId,
  });

  /// [routeId]'ye yeni bir fotoğraf ekler — SADECE rota sahibi çağırabilir
  /// (RLS reddi [RoutesFailure] olarak döner). `route-media` Storage
  /// bucket'ına `{routeId}/{rastgele_ad}.{fileExtension}` yoluna yazar,
  /// sonra `route_media`'ya bir satır ekler. Başarılıysa yeni [RouteMedia]
  /// (sırayı de içeren) döner — çağıran taraf (`RouteDetailController`)
  /// sunucuya tekrar sormadan yerel listeye ekleyebilsin diye.
  Future<Result<RouteMedia, RoutesFailure>> addRouteMedia({
    required String routeId,
    required List<int> bytes,
    required String fileExtension,
  });

  /// Bir fotoğrafı SİLER — hem Storage nesnesini hem `route_media`
  /// satırını (bu sırayla: Storage önce, aksi halde bir hata Storage'da
  /// erişilemez ama DB'de hâlâ referans edilen bir dosya bırakabilirdi).
  /// SADECE rota sahibi çağırabilir.
  Future<Result<void, RoutesFailure>> deleteRouteMedia({
    required String mediaId,
  });

  /// Bir rotayı KALICI olarak siler — Sprint 4.3'ün ASIL kabul kriteriydi
  /// ("rota silinince route_media satırları da (cascade ile) siliniyor —
  /// storage'daki dosyaların da silindiği ayrıca doğrulanır", bkz.
  /// `02_PROJE_BASLATMA_PROMPTU.md` > Sprint 4.3) ama şimdiye kadar
  /// uygulamada rota SİLME eylemi HİÇ yoktu — sadece `route_media`'nın
  /// TEK BAŞINA silinmesi (`deleteRouteMedia`) vardı. `route_media`
  /// satırları `routes` FK'sinde `on delete cascade` (bkz.
  /// `0013_route_media.sql`) — DB satırları otomatik silinir, ama
  /// Storage'daki GERÇEK dosyalar cascade'in KAPSAMI DIŞINDA
  /// (`deleteRouteMedia`'nın AYNI dersi), bu yüzden implementasyon önce
  /// TÜM fotoğrafları Storage'dan silip SONRA rota satırını silmeli.
  /// SADECE rota sahibi çağırabilir (RLS `routes` > `for delete`,
  /// `0003_routes.sql`) — başkasının rotasıysa [RouteNotFound] döner.
  Future<Result<void, RoutesFailure>> deleteRoute({required String routeId});

  /// Faz 5, Sprint 5.4'ün tamamlanışı — moderatörün inceleyeceği, henüz
  /// yayınlanmamış AI taslaklarını döner. Yetki kontrolü TAMAMEN RLS'te
  /// (`routes_select_ai_draft_moderator`, `0021_ai_draft_moderation.sql`)
  /// — moderatör DEĞİLSE boş liste döner (hata DEĞİL), çağıran taraf
  /// `ModerationScreen`'in deseniyle AYNI şekilde giriş noktasını zaten
  /// gizliyor.
  Future<Result<List<AiDraftRoute>, RoutesFailure>> listAiDrafts();

  /// Bir AI taslağını yayınlar ([approve] `true`) ya da reddeder
  /// (`false` — `status='removed'`). SADECE moderatör çağırabilir (RLS
  /// reddi [RoutesFailure] olarak döner) — bkz.
  /// `routes_update_ai_draft_moderator`'ın `with check`'i, status'u
  /// SADECE bu iki değere kısıtlıyor.
  Future<Result<void, RoutesFailure>> moderateAiDraft({
    required String routeId,
    required bool approve,
  });

  /// Kullanıcının KENDİ taslak rotasını yayınlar (`status: 'draft' →
  /// 'published'`) — `docs/01_MIMARI_VE_TEKNOLOJI.md`'nin "Yayınlamak
  /// açık bir eylem olmalı" kuralının (varsayılan gizli) mobil uygulamada
  /// eksik olan tek parçası; backend (RLS `routes_update_own`, sütun
  /// GRANT'i) zaten hazırdı, bu SADECE istemci tarafını tamamlıyor.
  /// Rota başkasınınsa (RLS reddi) [RouteNotFound] döner —
  /// [moderateAiDraft]'ın AYNI ayırt edilemez-red deseni.
  Future<Result<void, RoutesFailure>> publishRoute({required String routeId});
}
