import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/follow_list/application/follow_list_state.dart';
import 'package:routes/features/route_detail/application/route_detail_providers.dart'
    show socialPortProvider;

/// Bir sayfada istenen kullanıcı sayısı — `FeedController.
/// kFeedPageSize`'ın AYNI gerekçeli karşılığı.
const kFollowListPageSize = 20;

/// bkz. [FollowListController]. `profileControllerProvider`'daki gibi
/// family argümanı ([FollowListArgs]) notifier'ın kurucusuna gider — bkz.
/// o dosyadaki gerçek Riverpod 3 API notunun aynısı.
// ignore: specify_nonobvious_property_types
final followListControllerProvider =
    NotifierProvider.family<
      FollowListController,
      FollowListState,
      FollowListArgs
    >(FollowListController.new);

/// Takipçi/takip edilen liste ekranının durumunu yönetir (backlog: "Faz 4,
/// Sprint 4.1 — Takipçi/takip edilen LİSTESİ ekranı yok") — `FeedController`
/// ile AYNI gerekçeli deseni: filtre yok, tek bir ilk yükleme + "daha fazla
/// yükle".
final class FollowListController extends Notifier<FollowListState> {
  /// [args] — hangi kullanıcının hangi listesi (bkz. [FollowListArgs]).
  FollowListController(this.args);

  /// Bu controller'ın gösterdiği liste.
  final FollowListArgs args;

  @override
  FollowListState build() {
    // bkz. FeedController.build'in aynı gerekçeli notu.
    unawaited(Future.microtask(_load));
    return const FollowListState.initial();
  }

  Future<Result<List<FollowedUser>, SocialFailure>> _fetch({
    UserRoutesCursor? cursor,
  }) {
    final social = ref.read(socialPortProvider);
    return switch (args.mode) {
      FollowListMode.followers => social.listFollowers(
        userId: args.userId,
        // bkz. `FeedController._load`'daki AYNI satırın gerekçesi.
        // ignore: avoid_redundant_argument_values
        limit: kFollowListPageSize,
        cursor: cursor,
      ),
      FollowListMode.following => social.listFollowing(
        userId: args.userId,
        // bkz. yukarıdaki `listFollowers` dalının AYNI gerekçesi.
        // ignore: avoid_redundant_argument_values
        limit: kFollowListPageSize,
        cursor: cursor,
      ),
    };
  }

  Future<void> _load() async {
    state = state.copyWith(isLoading: true, hasMore: true);
    final result = await _fetch();
    state = result.when(
      ok: (results) => state.copyWith(
        results: results,
        isLoading: false,
        hasMore: results.length == kFollowListPageSize,
        clearFailure: true,
      ),
      err: (failure) => state.copyWith(isLoading: false, failure: failure),
    );
  }

  /// `FeedController.loadMore`'un AYNI gerekçeli deseni.
  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.results.isEmpty) {
      return;
    }
    state = state.copyWith(isLoadingMore: true);

    final result = await _fetch(
      cursor: UserRoutesCursor.fromFollowedUser(state.results.last),
    );

    state = result.when(
      ok: (nextPage) => state.copyWith(
        results: [...state.results, ...nextPage],
        isLoadingMore: false,
        hasMore: nextPage.length == kFollowListPageSize,
        clearFailure: true,
      ),
      err: (failure) => state.copyWith(isLoadingMore: false, failure: failure),
    );
  }
}
