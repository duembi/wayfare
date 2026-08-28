import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/app/router.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/auth/application/auth_providers.dart';

/// Bildirim listesi (Faz 4, Sprint 4.5). Hata durumunda BOŞ liste döner —
/// bildirim kutusu ikincil bir özellik, bir ağ hatasında tüm ekranı
/// kırmak yerine sessizce boş göstermek (ör. `discover_routes`'un ağ
/// hatası ele alışıyla AYNI "ikincil özellik asla ana akışı kesmez"
/// felsefesi) burada da uygun.
final FutureProvider<List<AppNotification>> notificationsListProvider =
    FutureProvider.autoDispose<List<AppNotification>>((ref) async {
      final result = await ref
          .watch(notificationPortProvider)
          .listNotifications();
      return result.when(ok: (value) => value, err: (_) => const []);
    });

/// Bildirim okundu işaretleme eylemi.
final class NotificationsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// Bir bildirimi okundu işaretler ve listeyi tazeler.
  Future<void> markAsRead(String notificationId) async {
    await ref
        .read(notificationPortProvider)
        .markAsRead(notificationId: notificationId);
    ref.invalidate(notificationsListProvider);
  }
}

/// bkz. [NotificationsController].
final notificationsControllerProvider =
    NotifierProvider<NotificationsController, AsyncValue<void>>(
      NotificationsController.new,
    );

/// Giriş/çıkış durumuna göre cihaz push token'ını otomatik kaydeder/siler
/// — `outboxAutoSyncProvider`'ın (bkz. `sync_providers.dart`) AYNI
/// "ref.listen ile ambient duruma tepki ver" deseni. `fireImmediately:
/// true` — uygulama zaten oturum açıkken (kalıcı oturum) başlatılırsa da
/// (`previous == null`, `next` dolu) token kaydını kaçırmaz.
final pushRegistrationProvider = Provider<void>((ref) {
  final notificationPort = ref.watch(notificationPortProvider);

  ref.listen<AsyncValue<AuthUser?>>(authStateProvider, (previous, next) {
    // Bu Riverpod sürümünde AsyncValue'nun `.valueOrNull`'ı yok, sadece
    // `.value` (zaten nullable) — bkz. `connectivity_banner.dart`'taki
    // aynı API farkı notu.
    final wasSignedIn = previous?.value != null;
    final isSignedIn = next.value != null;
    if (!wasSignedIn && isSignedIn) {
      unawaited(notificationPort.registerDevice());
    } else if (wasSignedIn && !isSignedIn) {
      unawaited(notificationPort.deregisterDevice());
    }
  }, fireImmediately: true);
});

/// Kullanıcı bir push bildirimine dokunup uygulamayı açtığında (arka
/// planda/kapalıyken) doğru ekrana yönlendirir — ADR-0009'un kabul
/// kriterinin "dokunma" kısmı.
final notificationTapNavigationProvider = Provider<void>((ref) {
  final notificationPort = ref.watch(notificationPortProvider);

  final subscription = notificationPort.onNotificationTapped.listen((
    notification,
  ) {
    final router = ref.read(routerProvider);
    switch (notification.type) {
      case AppNotificationType.newFollower:
        final actorId = notification.actorId;
        if (actorId != null) unawaited(router.push('/profile/$actorId'));
      case AppNotificationType.newComment:
        final routeId = notification.routeId;
        if (routeId != null) unawaited(router.push('/route/$routeId'));
    }
  });
  ref.onDispose(subscription.cancel);
});
