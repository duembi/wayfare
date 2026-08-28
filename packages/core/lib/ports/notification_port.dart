import 'package:core/domain/domain.dart';

/// Push bildirimleri için port (Faz 4, Sprint 4.5, ADR-0009).
///
/// Somut implementasyon (`FirebaseNotificationAdapter`, `packages/adapters`)
/// İKİ sorumluluğu birleştirir: cihaz SDK'sından (FCM) token almak VE bu
/// token'ı `push_tokens` tablosuna yazmak — ADR-0009'un "Mimari" bölümünün
/// 5. kararı ("istemci sadece register/deregister eder") gereği bu ikisi
/// pratikte hep birlikte değişiyor, `AuthPort`/`SocialPort` gibi ayrı bir
/// bölünme burada yapay olurdu.
abstract interface class NotificationPort {
  /// Cihazdan bir push token alır (izin istemek dahil) ve giriş yapmış
  /// kullanıcı adına `push_tokens`'a kaydeder. İzin reddedilirse
  /// [NotificationPermissionDenied] döner — bu bir HATA değil, meşru bir
  /// kullanıcı tercihi, çağıran taraf bunu sessizce yutabilir.
  ///
  /// Token yenilendiğinde (FCM'in kendi rotasyonu) otomatik olarak tekrar
  /// kaydeder — çağıran tarafın bunu elle tekrar çağırmasına gerek yok.
  Future<Result<void, NotificationFailure>> registerDevice();

  /// Çıkış yaparken çağrılır — bu cihazın token'ını `push_tokens`'tan siler
  /// (bkz. `push_tokens` tablosunun `unique (user_id, token)` kısıtının
  /// doc'u: aynı cihazda hesap değişimi ancak istemci bunu elle temizlerse
  /// güvenli).
  Future<Result<void, NotificationFailure>> deregisterDevice();

  /// Giriş yapmış kullanıcının bildirimlerini en yeniden en eskiye döner.
  Future<Result<List<AppNotification>, NotificationFailure>>
  listNotifications();

  /// Bir bildirimi okundu işaretler.
  Future<Result<void, NotificationFailure>> markAsRead({
    required String notificationId,
  });

  /// Kullanıcı bir push bildirimine dokunup uygulamayı açtığında (arka
  /// planda veya kapalıyken) yayınlanır — sunum katmanı bunu doğru ekrana
  /// (profil/rota detayı) yönlendirmek için dinler.
  Stream<AppNotification> get onNotificationTapped;
}
