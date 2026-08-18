import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/discovery/application/discovery_state.dart';
import 'package:routes/features/location/application/location_providers.dart';

/// [RoutesPort]'un somut implementasyonu.
final routesPortProvider = Provider<RoutesPort>((ref) {
  return SupabaseRoutesAdapter(ref.watch(supabaseClientProvider));
});

/// bkz. [DiscoveryController].
final discoveryControllerProvider =
    NotifierProvider<DiscoveryController, DiscoveryState>(
      DiscoveryController.new,
    );

/// Keşif ekranının filtre akışını ("mod → kategori → sonuç") ve sorgu
/// durumunu yönetir. Mod veya kategori seçimi her değiştiğinde otomatik
/// olarak yeniden sorgular — route_editor'daki debounce'un aksine burada
/// gerekmiyor: sürükleme gibi frame-başı olay yok, chip dokunuşları zaten
/// seyrek.
final class DiscoveryController extends Notifier<DiscoveryState> {
  @override
  DiscoveryState build() {
    // `_search`'ün İLK satırı `state = ...` yazıyor — `build()` henüz
    // dönmemişken (provider daha "mount" olmamışken) bunu SENKRON
    // tetiklemek "Tried to read the state of an uninitialized provider"
    // hatası veriyor (gerçek widget testiyle yakalandı). `Future.microtask`
    // çalıştırmayı mevcut senkron çağrı yığını (build()'in dönüşü dahil)
    // bitene kadar erteliyor. `setMode`/`toggleCategory`'den çağrılan
    // `_search()` bu soruna sahip DEĞİL — onlar zaten build() sonrası,
    // provider mount olduktan sonra tetikleniyor.
    unawaited(Future.microtask(_search));
    return const DiscoveryState.initial();
  }

  /// Mod filtresini değiştirir — tekrar aynı moda dokunmak filtreyi
  /// temizler ("Hepsi").
  void setMode(TravelMode? mode) {
    state = mode == state.mode
        ? state.copyWith(clearMode: true)
        : state.copyWith(mode: mode);
    unawaited(_search());
  }

  /// Verilen kategoriyi seçili kümeye ekler/çıkarır.
  void toggleCategory(RouteCategory category) {
    final categories = {...state.categories};
    if (!categories.remove(category)) categories.add(category);
    state = state.copyWith(categories: categories);
    unawaited(_search());
  }

  /// Arama yarıçapını (metre) değiştirir (backlog: "discover_routes sabit
  /// 15km arama yarıçapı") — mod/kategori filtreleriyle aynı desen,
  /// değişince otomatik yeniden sorgular.
  void setRadius(double radiusM) {
    state = state.copyWith(radiusM: radiusM);
    unawaited(_search());
  }

  Future<void> _search() async {
    state = state.copyWith(isLoading: true);

    final position = await ref.read(locationPortProvider).getCurrentPosition();
    final result = await ref
        .read(routesPortProvider)
        .discoverRoutes(
          near: position,
          mode: state.mode,
          categories: state.categories,
          radiusM: state.radiusM,
        );

    state = result.when(
      ok: (results) => state.copyWith(
        results: results,
        isLoading: false,
        clearFailure: true,
      ),
      // Eski sonuçlar BİLEREK silinmiyor — bkz. DiscoveryState.results doc'u.
      err: (failure) => state.copyWith(isLoading: false, failure: failure),
    );
  }
}
