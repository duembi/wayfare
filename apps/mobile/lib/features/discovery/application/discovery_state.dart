import 'package:core/core.dart';
import 'package:meta/meta.dart';

/// Keşif ekranının tüm UI durumu — filtre seçimleri ("mod → kategori")
/// senkron, [results] Supabase'den asenkron gelir (bkz.
/// `DiscoveryController`).
@immutable
final class DiscoveryState {
  /// [DiscoveryState] oluşturur.
  const DiscoveryState({
    this.mode,
    this.categories = const {},
    this.radiusM = 15000,
    this.results = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.failure,
  });

  /// Boş bir keşif ekranı — hiç filtre seçili değil ("Hepsi"), sonuç yok.
  const DiscoveryState.initial()
    : mode = null,
      categories = const {},
      radiusM = 15000,
      results = const [],
      isLoading = false,
      isLoadingMore = false,
      hasMore = true,
      failure = null;

  /// Seçili ulaşım modu — `null` = "Hepsi" (filtre yok).
  final TravelMode? mode;

  /// Seçili kategoriler — boş = "Hepsi" (filtre yok).
  final Set<RouteCategory> categories;

  /// Arama yarıçapı (metre) — backlog: "discover_routes sabit 15km arama
  /// yarıçapı", varsayılan `RoutesPort.discoverRoutes`'un kendi
  /// varsayılanıyla aynı (15000 = 15km).
  final double radiusM;

  /// En son başarılı sorgu sonucu — yeni bir sorgu sürerken veya
  /// başarısız olduğunda bile ESKİ sonuç silinmez (liste aniden boşalmasın).
  final List<RouteSummary> results;

  /// İLK sayfa için bir `discoverRoutes` isteği sürüyor mu — filtre
  /// değişince tetiklenen sorgu. [isLoadingMore]'dan AYRI: ikisi aynı anda
  /// true olamaz (bir filtre değişimi zaten mevcut "daha fazla yükle"
  /// isteğini anlamsız kılar, `DiscoveryController._search` [results]'ı
  /// tamamen yeniden kurar).
  final bool isLoading;

  /// Backlog: "discover_routes basit LIMIT/OFFSET sayfalama kullanıyor" —
  /// keyset sayfalamaya geçildikten sonra eklenen "daha fazla yükle"
  /// isteği sürüyor mu (bkz. `DiscoveryController.loadMore`).
  final bool isLoadingMore;

  /// Son sayfanın DOLU (== `limit`) gelip gelmediği — `false` ise sunucuda
  /// gösterilecek başka rota kalmadığı anlamına gelir, "daha fazla yükle"
  /// düğmesi artık gösterilmemeli. Yeni bir arama (`_search`) her zaman
  /// `true`'ya sıfırlar — henüz hiçbir sayfa istenmedi.
  final bool hasMore;

  /// En son isteğin hatası, varsa. Başarılı bir istek bunu temizler.
  final RoutesFailure? failure;

  /// Alanları seçici olarak değiştiren bir kopya döner. `mode`/`failure`
  /// `null` YAPMAK için `clearMode`/`clearFailure` bayraklarını kullan —
  /// bkz. `RouteEditorState.copyWith`'in aynı gerekçeli notu.
  DiscoveryState copyWith({
    TravelMode? mode,
    bool clearMode = false,
    Set<RouteCategory>? categories,
    double? radiusM,
    List<RouteSummary>? results,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    RoutesFailure? failure,
    bool clearFailure = false,
  }) {
    return DiscoveryState(
      mode: clearMode ? null : (mode ?? this.mode),
      categories: categories ?? this.categories,
      radiusM: radiusM ?? this.radiusM,
      results: results ?? this.results,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }
}
