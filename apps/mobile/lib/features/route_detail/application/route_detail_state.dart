import 'package:core/core.dart';
import 'package:meta/meta.dart';

/// Rota detay ekranının tüm durumu (Sprint 2.2) — rota bilgisi, yıldız
/// durumu ve yorumlar ayrı ayrı yüklenip ayrı ayrı hata verebiliyor, bu
/// yüzden üç ayrı yükleniyor/hata çifti tutuluyor (`RouteEditorState`'in
/// `plan`/`routingFailure` çiftiyle aynı desen).
@immutable
final class RouteDetailState {
  /// [RouteDetailState] oluşturur.
  const RouteDetailState({
    this.detail,
    this.isLoadingDetail = false,
    this.detailFailure,
    this.isStarred = false,
    this.isTogglingStar = false,
    this.comments = const [],
    this.isLoadingComments = false,
    this.isSubmittingComment = false,
    this.socialFailure,
  });

  /// Boş bir detay ekranı — henüz hiçbir şey yüklenmedi.
  const RouteDetailState.initial()
    : detail = null,
      isLoadingDetail = true,
      detailFailure = null,
      isStarred = false,
      isTogglingStar = false,
      comments = const [],
      isLoadingComments = true,
      isSubmittingComment = false,
      socialFailure = null;

  /// Rota detayı — yüklenene kadar `null`.
  final RouteDetail? detail;

  /// Rota detayı sürüyor mu.
  final bool isLoadingDetail;

  /// Rota detayı yüklenirken oluşan hata, varsa.
  final RoutesFailure? detailFailure;

  /// Giriş yapmış kullanıcı bu rotayı yıldızlamış mı.
  final bool isStarred;

  /// Yıldızlama/yıldız geri çekme isteği sürüyor mu (optimistic UI —
  /// bkz. `RouteDetailController.toggleStar`'ın kendi doc'u).
  final bool isTogglingStar;

  /// Yorumlar, en eskiden en yeniye.
  final List<RouteComment> comments;

  /// Yorumlar sürüyor mu.
  final bool isLoadingComments;

  /// Yeni bir yorum gönderme isteği sürüyor mu.
  final bool isSubmittingComment;

  /// En son sosyal işlemin (yıldız/yorum/rapor/engelle) hatası, varsa.
  final SocialFailure? socialFailure;

  /// Alanları seçici olarak değiştiren bir kopya döner. `detailFailure`/
  /// `socialFailure` `null` YAPMAK için `clearDetailFailure`/
  /// `clearSocialFailure` bayraklarını kullan — bkz.
  /// `RouteEditorState.copyWith`'in aynı gerekçeli notu.
  RouteDetailState copyWith({
    RouteDetail? detail,
    bool? isLoadingDetail,
    RoutesFailure? detailFailure,
    bool clearDetailFailure = false,
    bool? isStarred,
    bool? isTogglingStar,
    List<RouteComment>? comments,
    bool? isLoadingComments,
    bool? isSubmittingComment,
    SocialFailure? socialFailure,
    bool clearSocialFailure = false,
  }) {
    return RouteDetailState(
      detail: detail ?? this.detail,
      isLoadingDetail: isLoadingDetail ?? this.isLoadingDetail,
      detailFailure: clearDetailFailure
          ? null
          : (detailFailure ?? this.detailFailure),
      isStarred: isStarred ?? this.isStarred,
      isTogglingStar: isTogglingStar ?? this.isTogglingStar,
      comments: comments ?? this.comments,
      isLoadingComments: isLoadingComments ?? this.isLoadingComments,
      isSubmittingComment: isSubmittingComment ?? this.isSubmittingComment,
      socialFailure: clearSocialFailure
          ? null
          : (socialFailure ?? this.socialFailure),
    );
  }
}
