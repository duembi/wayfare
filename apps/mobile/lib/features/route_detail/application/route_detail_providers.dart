import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/discovery/application/discovery_providers.dart';
import 'package:routes/features/route_detail/application/route_detail_state.dart';

/// [SocialPort]'un somut implementasyonu.
final socialPortProvider = Provider<SocialPort>((ref) {
  return SupabaseSocialAdapter(ref.watch(supabaseClientProvider));
});

/// bkz. [RouteDetailController]. Rota kimliğine göre ayrı bir controller
/// örneği (`family`) — repodaki ilk family provider, farklı rotaların
/// detay durumu birbirine karışmasın diye gerekiyor.
///
/// Riverpod 3'te family argümanı `build()`'e DEĞİL, `create` callback'i
/// üzerinden notifier'ın KURUCUSUNA gider (`NotifierT Function(ArgT arg)`)
/// — eski `FamilyNotifier<State, Arg>` + `build(Arg arg)` deseni bu
/// sürümde yok (gerçek `dart analyze` ile denenip düzeltildi:
/// `Notifier<State>`'in `build()`'i her zaman parametresiz).
// `NotifierProvider.family`'in döndürdüğü tam tip
// (`NotifierProviderFamily<...>`) public API'den import edilebilir değil
// (gerçek `dart analyze` ile
// denendi: `undefined_class`); tip çıkarımına bırakmak burada tek pratik yol.
// ignore: specify_nonobvious_property_types
final routeDetailControllerProvider =
    NotifierProvider.family<RouteDetailController, RouteDetailState, String>(
      RouteDetailController.new,
    );

/// Rota detay ekranının durumunu yönetir: rota bilgisi + yıldız durumu +
/// yorumlar paralel yüklenir, yıldızlama optimistic UI ile çalışır
/// (docs/01_MIMARI_VE_TEKNOLOJI.md Prensip 7: "anında doldur, arka planda
/// gönder, hata olursa geri al").
final class RouteDetailController extends Notifier<RouteDetailState> {
  /// [routeId] — `routeDetailControllerProvider`'ın family argümanı
  /// üzerinden kurucuya geçirilir (bkz. yukarıdaki not).
  RouteDetailController(this.routeId);

  /// Bu controller örneğinin bağlı olduğu rota.
  final String routeId;

  @override
  RouteDetailState build() {
    // bkz. DiscoveryController.build'in aynı gerekçeli notu — provider
    // henüz mount olmadan senkron `state =` yazmamak için microtask.
    unawaited(Future.microtask(_loadDetail));
    unawaited(Future.microtask(_loadStarStatus));
    unawaited(Future.microtask(_loadComments));
    unawaited(Future.microtask(_loadMedia));
    return const RouteDetailState.initial();
  }

  /// Faz 4, Sprint 4.3 — fotoğrafları yükler.
  Future<void> _loadMedia() async {
    final result = await ref
        .read(routesPortProvider)
        .getRouteMedia(routeId: routeId);
    state = result.when(
      ok: (media) => state.copyWith(media: media, isLoadingMedia: false),
      err: (failure) =>
          state.copyWith(isLoadingMedia: false, mediaFailure: failure),
    );
  }

  /// Rotaya yeni bir fotoğraf ekler — SADECE rota sahibi çağırmalı
  /// (`RoutesPort.addRouteMedia`'nın RLS kısıtı zaten bunu zorunlu kılıyor,
  /// UI ayrıca `RouteDetailScreen`'in düzenleme ikonunun sadece kendi
  /// rotasında gösterilmesiyle aynı desende gizliyor). Başarılıysa
  /// sunucuya tekrar sormadan yerel listeye ekler.
  Future<void> uploadPhoto({
    required List<int> bytes,
    required String fileExtension,
  }) async {
    state = state.copyWith(isUploadingMedia: true, clearMediaFailure: true);
    final result = await ref
        .read(routesPortProvider)
        .addRouteMedia(
          routeId: routeId,
          bytes: bytes,
          fileExtension: fileExtension,
        );
    state = result.when(
      ok: (added) => state.copyWith(
        media: [...state.media, added],
        isUploadingMedia: false,
      ),
      err: (failure) =>
          state.copyWith(isUploadingMedia: false, mediaFailure: failure),
    );
  }

  /// Bir fotoğrafı siler — başarılıysa yerel listeden çıkarır.
  Future<void> deletePhoto(String mediaId) async {
    final result = await ref
        .read(routesPortProvider)
        .deleteRouteMedia(mediaId: mediaId);
    state = result.when(
      ok: (_) => state.copyWith(
        media: [
          for (final item in state.media)
            if (item.id != mediaId) item,
        ],
        clearMediaFailure: true,
      ),
      err: (failure) => state.copyWith(mediaFailure: failure),
    );
  }

  Future<void> _loadDetail() async {
    final result = await ref
        .read(routesPortProvider)
        .getRouteDetail(routeId: routeId);
    state = result.when(
      ok: (detail) => state.copyWith(
        detail: detail,
        isLoadingDetail: false,
        clearDetailFailure: true,
      ),
      err: (failure) =>
          state.copyWith(isLoadingDetail: false, detailFailure: failure),
    );
    // Backlog: "hotness'ın TAM formülü uygulanmadı" — görüntülenme
    // sayacını besler (bkz. `RoutesPort.recordRouteView`'in kendi doc'u).
    // Bilerek fire-and-forget: bir görüntüleme sayacının başarısız olması
    // ekranı ASLA etkilememeli, sonuç hiç okunmuyor. Detay yüklenemediyse
    // (draft/erişimsiz/ağ hatası) HİÇ çağrılmaz — RPC zaten sadece
    // yayınlanmış bir rotada bir şey yapar, ama başarısız bir yükleme
    // sonrası gereksiz bir istek atmamak için burada erken çıkılıyor.
    if (result.isOk) {
      unawaited(ref.read(routesPortProvider).recordRouteView(routeId: routeId));
    }
  }

  Future<void> _loadStarStatus() async {
    final result = await ref
        .read(socialPortProvider)
        .isRouteStarredByMe(routeId: routeId);
    state = state.copyWith(isStarred: result.valueOrNull ?? false);
  }

  Future<void> _loadComments() async {
    final result = await ref
        .read(socialPortProvider)
        .listComments(routeId: routeId);
    state = result.when(
      ok: (comments) => state.copyWith(
        comments: comments,
        isLoadingComments: false,
        clearSocialFailure: true,
      ),
      err: (failure) => state.copyWith(
        isLoadingComments: false,
        socialFailure: failure,
      ),
    );
  }

  /// Yıldız durumunu tersine çevirir — ANINDA UI'a yansır, sunucu isteği
  /// arka planda gider, başarısız olursa eski duruma dönülür.
  Future<void> toggleStar() async {
    final wasStarred = state.isStarred;
    state = state.copyWith(
      isStarred: !wasStarred,
      isTogglingStar: true,
      clearSocialFailure: true,
    );

    final social = ref.read(socialPortProvider);
    final result = wasStarred
        ? await social.unstarRoute(routeId: routeId)
        : await social.starRoute(routeId: routeId);

    state = result.when(
      ok: (_) => state.copyWith(isTogglingStar: false),
      err: (failure) => state.copyWith(
        isStarred: wasStarred,
        isTogglingStar: false,
        socialFailure: failure,
      ),
    );
  }

  /// Kendi taslak rotasını yayınlar — `docs/01_MIMARI_VE_TEKNOLOJI.md`'nin
  /// "Yayınlamak açık bir eylem olmalı" kuralının eksik kalan mobil
  /// tarafı. `toggleStar`'ın AKSİNE optimistic değil (geri alınamaz bir
  /// eylem, sunucu onayını beklemek daha güvenli) — başarılıysa `detail`
  /// yerinde `status: published` ile güncellenir, ekran "Yayınla"
  /// butonunu kaybeder.
  Future<void> publish() async {
    final current = state.detail;
    if (current == null) return;

    state = state.copyWith(isPublishing: true, clearDetailFailure: true);
    final result = await ref
        .read(routesPortProvider)
        .publishRoute(routeId: routeId);

    state = result.when(
      ok: (_) => state.copyWith(
        detail: RouteDetail(
          id: current.id,
          creatorId: current.creatorId,
          creatorUsername: current.creatorUsername,
          title: current.title,
          description: current.description,
          status: RouteStatus.published,
          categories: current.categories,
          mode: current.mode,
          lengthM: current.lengthM,
          estDurationS: current.estDurationS,
          elevationGainM: current.elevationGainM,
          starCount: current.starCount,
          commentCount: current.commentCount,
          completionCount: current.completionCount,
          createdAt: current.createdAt,
        ),
        isPublishing: false,
      ),
      err: (failure) =>
          state.copyWith(isPublishing: false, detailFailure: failure),
    );
  }

  /// Yeni bir yorum gönderir, başarılıysa listeye ekler.
  Future<void> submitComment(String body) async {
    state = state.copyWith(isSubmittingComment: true, clearSocialFailure: true);
    final result = await ref
        .read(socialPortProvider)
        .addComment(routeId: routeId, body: body);
    state = result.when(
      ok: (comment) => state.copyWith(
        comments: [...state.comments, comment],
        isSubmittingComment: false,
      ),
      err: (failure) => state.copyWith(
        isSubmittingComment: false,
        socialFailure: failure,
      ),
    );
  }

  /// Kendi yorumunu siler, başarılıysa listeden çıkarır.
  Future<void> deleteComment(String commentId) async {
    final result = await ref
        .read(socialPortProvider)
        .deleteComment(commentId: commentId);
    state = result.when(
      ok: (_) => state.copyWith(
        comments: [
          for (final comment in state.comments)
            if (comment.id != commentId) comment,
        ],
      ),
      err: (failure) => state.copyWith(socialFailure: failure),
    );
  }

  /// İçeriği/kullanıcıyı raporlar — sonucu çağıran (UI) bir snackbar için
  /// doğrudan kullanır, kalıcı state'e yazılmıyor (tek seferlik eylem).
  Future<Result<void, SocialFailure>> reportContent({
    required ReportTargetType targetType,
    required String targetId,
    required String reason,
  }) {
    return ref
        .read(socialPortProvider)
        .reportContent(
          targetType: targetType,
          targetId: targetId,
          reason: reason,
        );
  }

  /// Rotanın sahibini engeller.
  Future<Result<void, SocialFailure>> blockCreator(String creatorId) {
    return ref.read(socialPortProvider).blockUser(userId: creatorId);
  }

  /// Kendi rotasını KALICI olarak siler — Sprint 4.3'ün asıl kabul
  /// kriteriydi (bkz. `RoutesPort.deleteRoute`'un doc'u). Ekranın kendisi
  /// (`route_detail_screen.dart`) başarılı sonuçta geri navigasyonu
  /// yapıyor — `state`'e yazmıyoruz, controller bu noktada zaten
  /// dispose olmak üzere.
  Future<Result<void, RoutesFailure>> deleteRoute() {
    return ref.read(routesPortProvider).deleteRoute(routeId: routeId);
  }
}
