import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/discovery/application/discovery_providers.dart';
import 'package:routes/features/feed/application/feed_state.dart';
import 'package:routes/features/location/application/location_providers.dart';

/// Bir sayfada istenen rota sayısı — `DiscoveryController.
/// kDiscoveryPageSize`'ın AYNI gerekçeli karşılığı, takip akışı için.
const kFeedPageSize = 20;

/// bkz. [FeedController].
final feedControllerProvider = NotifierProvider<FeedController, FeedState>(
  FeedController.new,
);

/// Takip akışı ekranının durumunu yönetir (Faz 4, Sprint 4.2) —
/// `DiscoveryController`'ın AYNI gerekçeli deseni, filtre YOK, tek bir
/// ilk yükleme + "daha fazla yükle".
final class FeedController extends Notifier<FeedState> {
  @override
  FeedState build() {
    // bkz. DiscoveryController.build'in aynı gerekçeli notu.
    unawaited(Future.microtask(_load));
    return const FeedState.initial();
  }

  Future<void> _load() async {
    state = state.copyWith(isLoading: true, hasMore: true);

    final position = await ref.read(locationPortProvider).getCurrentPosition();
    final result = await ref
        .read(routesPortProvider)
        .getFollowingFeed(
          near: position,
          // bkz. DiscoveryController._search'teki AYNI satırın gerekçesi
          // — `hasMore` hesabı bu sabitle karşılaştırıyor, port'un
          // varsayılanına sessizce bağımlı kalmamalı.
          // ignore: avoid_redundant_argument_values
          limit: kFeedPageSize,
        );

    state = result.when(
      ok: (results) => state.copyWith(
        results: results,
        isLoading: false,
        hasMore: results.length == kFeedPageSize,
        clearFailure: true,
      ),
      err: (failure) => state.copyWith(isLoading: false, failure: failure),
    );
  }

  /// `DiscoveryController.loadMore`'un AYNI gerekçeli deseni.
  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.results.isEmpty) {
      return;
    }
    state = state.copyWith(isLoadingMore: true);

    final position = await ref.read(locationPortProvider).getCurrentPosition();
    final result = await ref
        .read(routesPortProvider)
        .getFollowingFeed(
          near: position,
          // bkz. `_load`'taki AYNI satırın gerekçesi.
          // ignore: avoid_redundant_argument_values
          limit: kFeedPageSize,
          cursor: UserRoutesCursor.fromRouteSummary(state.results.last),
        );

    state = result.when(
      ok: (nextPage) => state.copyWith(
        results: [...state.results, ...nextPage],
        isLoadingMore: false,
        hasMore: nextPage.length == kFeedPageSize,
        clearFailure: true,
      ),
      err: (failure) => state.copyWith(isLoadingMore: false, failure: failure),
    );
  }

  /// Kullanıcı "yenile" ederse (ör. yeni birini takip ettikten sonra geri
  /// dönüş) akışı BAŞTAN yükler — `_load`'ın kendisi zaten `hasMore`'u
  /// sıfırlıyor, sadece dışa açık bir isim.
  Future<void> refresh() => _load();
}
