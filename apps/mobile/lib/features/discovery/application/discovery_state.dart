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
    this.results = const [],
    this.isLoading = false,
    this.failure,
  });

  /// Boş bir keşif ekranı — hiç filtre seçili değil ("Hepsi"), sonuç yok.
  const DiscoveryState.initial()
    : mode = null,
      categories = const {},
      results = const [],
      isLoading = false,
      failure = null;

  /// Seçili ulaşım modu — `null` = "Hepsi" (filtre yok).
  final TravelMode? mode;

  /// Seçili kategoriler — boş = "Hepsi" (filtre yok).
  final Set<RouteCategory> categories;

  /// En son başarılı sorgu sonucu — yeni bir sorgu sürerken veya
  /// başarısız olduğunda bile ESKİ sonuç silinmez (liste aniden boşalmasın).
  final List<RouteSummary> results;

  /// Bir `discoverRoutes` isteği sürüyor mu.
  final bool isLoading;

  /// En son isteğin hatası, varsa. Başarılı bir istek bunu temizler.
  final RoutesFailure? failure;

  /// Alanları seçici olarak değiştiren bir kopya döner. `mode`/`failure`
  /// `null` YAPMAK için `clearMode`/`clearFailure` bayraklarını kullan —
  /// bkz. `RouteEditorState.copyWith`'in aynı gerekçeli notu.
  DiscoveryState copyWith({
    TravelMode? mode,
    bool clearMode = false,
    Set<RouteCategory>? categories,
    List<RouteSummary>? results,
    bool? isLoading,
    RoutesFailure? failure,
    bool clearFailure = false,
  }) {
    return DiscoveryState(
      mode: clearMode ? null : (mode ?? this.mode),
      categories: categories ?? this.categories,
      results: results ?? this.results,
      isLoading: isLoading ?? this.isLoading,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }
}
