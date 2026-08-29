import 'package:core/domain/domain.dart';

/// Yıldızlama, yorumlar ve rapor/engelleme (moderasyon iskeleti) için port
/// (Sprint 2.2) — `packages/adapters`'daki somut implementasyon (bugün
/// Supabase) bunun arkasında değişebilir.
///
/// `AuthPort` gibi çok metotlu: bu dört eylem tek bir "sosyal etkileşim"
/// kavramsal sınırı altında birlikte değişiyor (RLS politikaları aynı
/// migration'da, aynı tasarım kararlarına bağlı — bkz.
/// `0005_social_signal.sql`), `RoutingPort`/`RoutesPort` gibi tek-metotlu
/// ayırmak burada yapay bir bölünme olurdu.
abstract interface class SocialPort {
  /// Giriş yapmış kullanıcının bu rotayı yıldızlayıp yıldızlamadığını
  /// döner.
  Future<Result<bool, SocialFailure>> isRouteStarredByMe({
    required String routeId,
  });

  /// Rotayı yıldızlar. Kendi rotasını veya bir taslağı yıldızlamaya
  /// çalışmak [SocialActionNotAllowed] döner (RLS reddi).
  Future<Result<void, SocialFailure>> starRoute({required String routeId});

  /// Daha önce verilen yıldızı geri çeker.
  Future<Result<void, SocialFailure>> unstarRoute({required String routeId});

  /// Bir rotanın yorumlarını (beni engelleyenler HARİÇ — RLS otomatik
  /// filtreler) en yeniden en eskiye döner.
  Future<Result<List<RouteComment>, SocialFailure>> listComments({
    required String routeId,
  });

  /// Rotaya yeni bir yorum ekler. Bir taslağa yorum yapmaya çalışmak
  /// [SocialActionNotAllowed] döner.
  Future<Result<RouteComment, SocialFailure>> addComment({
    required String routeId,
    required String body,
  });

  /// Kendi yorumunu siler.
  Future<Result<void, SocialFailure>> deleteComment({
    required String commentId,
  });

  /// İçerik/kullanıcı raporu oluşturur — bir moderatörün incelemesi Faz
  /// 4'ün kapsamında, bu sadece raporu kaydeder.
  Future<Result<void, SocialFailure>> reportContent({
    required ReportTargetType targetType,
    required String targetId,
    required String reason,
  });

  /// Bir kullanıcıyı engeller — engellenen kullanıcının rotaları keşif
  /// listesinden, yorumları görünürlükten çıkar (RLS, bkz.
  /// `discover_routes`/`route_comments_select_visible`). Kendini
  /// engellemeye çalışmak [SocialActionNotAllowed] döner.
  Future<Result<void, SocialFailure>> blockUser({required String userId});

  /// Engeli kaldırır.
  Future<Result<void, SocialFailure>> unblockUser({required String userId});

  /// Verilen kullanıcıyı takip eder (Faz 4, Sprint 4.1) — kendini takip
  /// etmeye ya da kendisini engelleyen birini takip etmeye çalışmak
  /// [SocialActionNotAllowed] döner (bkz. `follows_check` kısıtı ve
  /// `follows_insert_own` politikasının `is_blocked_by` kontrolü,
  /// `0010_follows.sql`).
  Future<Result<void, SocialFailure>> followUser({required String userId});

  /// Takipten çıkar.
  Future<Result<void, SocialFailure>> unfollowUser({required String userId});

  /// Giriş yapmış kullanıcının [userId]'yi takip edip etmediğini döner.
  Future<Result<bool, SocialFailure>> isFollowing({required String userId});

  /// [userId]'yi takip eden kullanıcıları, en yeni takipten en eskiye
  /// döner (backlog: "Takipçi/takip edilen LİSTESİ ekranı yok").
  /// `follows_select_all` RLS'i zaten herkese açık — çağıran kimliği
  /// SADECE görüntülenen [userId]'nin hangi profil olduğunu belirler,
  /// giriş yapmış kullanıcı için ek bir kısıtlama yok.
  Future<Result<List<FollowedUser>, SocialFailure>> listFollowers({
    required String userId,
    int limit = 20,
    UserRoutesCursor? cursor,
  });

  /// [userId]'nin takip ettiği kullanıcıları, en yeni takipten en eskiye
  /// döner — `listFollowers`'ın AYNI gerekçeli karşılığı, `follows`'un
  /// diğer yönü.
  Future<Result<List<FollowedUser>, SocialFailure>> listFollowing({
    required String userId,
    int limit = 20,
    UserRoutesCursor? cursor,
  });

  /// Moderasyon kuyruğunu döner — SADECE `profiles.role == 'moderator'`
  /// olan kullanıcılar için anlamlı sonuç verir (Faz 4, Sprint 4.4);
  /// `reports_select_moderator` RLS'i (bkz. `0014_moderation.sql`)
  /// başkası için zaten boş/kısıtlı bir sonuç döner, bu metot ekstra bir
  /// yetki kontrolü YAPMIYOR — çağıran taraf (`ModerationScreen`) zaten
  /// `Profile.isModerator` ile giriş noktasını gizliyor.
  Future<Result<List<ModeratorReport>, SocialFailure>> listReports();

  /// Bir raporun moderasyon durumunu günceller — SADECE moderatörler
  /// çağırabilir (`reports_update_moderator` RLS reddi
  /// [SocialActionNotAllowed] olarak döner).
  Future<Result<void, SocialFailure>> updateReportStatus({
    required String reportId,
    required ReportStatus status,
  });
}
