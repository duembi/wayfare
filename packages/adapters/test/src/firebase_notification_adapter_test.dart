import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

// `infra/supabase` altında yerel bir Supabase çalışıyor olmalı
// (`supabase start`) — gerçek `notifications`/`follows`/`route_comments`
// tablolarına karşı çalışır, mock değil (bkz.
// `infra/supabase/migrations/0015_notifications.sql`). RLS'in KRİTİK
// doğrulaması zaten pgTAP'ta (`infra/supabase/tests/notifications_test.sql`)
// — bu test SADECE `FirebaseNotificationAdapter`'ın Supabase'e dokunan
// tarafını (listNotifications/markAsRead) doğrular.
//
// `registerDevice`/`deregisterDevice`/`onNotificationTapped` BİLEREK
// test EDİLMİYOR — bunlar gerçek `FirebaseMessaging.instance`'a ihtiyaç
// duyar, ki bu da `Firebase.initializeApp()` (dolayısıyla bir gerçek
// Firebase projesi + `google-services.json`) gerektirir; tıpkı
// `flutter_tts`/`flutter_compass` adapter'larının (packages/adapters'ta
// hiç test dosyası olmayan tek başına platform-SDK sarmalayıcıları)
// test edilmemesi gibi. Adapter, constructor'da `FirebaseMessaging`'e
// DOKUNMAYACAK şekilde bilerek yazıldı (bkz. adapter doc'u) — bu testin
// var olabilmesinin sebebi tam olarak bu.
const _url = 'http://127.0.0.1:54321';
const _anonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.'
    'CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0';

void main() {
  late SupabaseClient aliceClient;
  late SupabaseClient bobClient;
  late NotificationPort aliceNotifications;

  String uniqueEmail(String prefix) =>
      '$prefix-notif-test-'
      '${DateTime.now().microsecondsSinceEpoch}@example.com';

  Future<SupabaseClient> signedInClient(String email) async {
    final client = SupabaseClient(
      _url,
      _anonKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );
    final result = await SupabaseAuthAdapter(
      client,
    ).signUpWithEmail(email: email, password: 'StrongPass123!');
    expect(result.isOk, isTrue);
    return client;
  }

  setUp(() async {
    aliceClient = await signedInClient(uniqueEmail('alice'));
    bobClient = await signedInClient(uniqueEmail('bob'));
    aliceNotifications = FirebaseNotificationAdapter(aliceClient);
  });

  tearDown(() async {
    await aliceClient.dispose();
    await bobClient.dispose();
  });

  test(
    "bob, alice'i takip edince alice'in listesinde new_follower belirir",
    () async {
      final aliceId = aliceClient.auth.currentUser!.id;
      await bobClient.from('follows').insert({
        'follower_id': bobClient.auth.currentUser!.id,
        'followed_id': aliceId,
      });

      final result = await aliceNotifications.listNotifications();
      expect(result.isOk, isTrue);
      final list =
          (result as Ok<List<AppNotification>, NotificationFailure>).value;
      expect(list, hasLength(1));
      expect(list.single.type, AppNotificationType.newFollower);
      expect(list.single.actorId, bobClient.auth.currentUser!.id);
      expect(list.single.isRead, isFalse);
    },
  );

  test('markAsRead sonrası bildirim okundu olarak işaretleniyor', () async {
    final aliceId = aliceClient.auth.currentUser!.id;
    await bobClient.from('follows').insert({
      'follower_id': bobClient.auth.currentUser!.id,
      'followed_id': aliceId,
    });

    final before = await aliceNotifications.listNotifications();
    final notificationId =
        (before as Ok<List<AppNotification>, NotificationFailure>)
            .value
            .single
            .id;

    final markResult = await aliceNotifications.markAsRead(
      notificationId: notificationId,
    );
    expect(markResult.isOk, isTrue);

    final after = await aliceNotifications.listNotifications();
    final list =
        (after as Ok<List<AppNotification>, NotificationFailure>).value;
    expect(list.single.isRead, isTrue);
  });

  test(
    "bob kendi rotasına yorum yapınca kendine bildirim gitmiyor, alice'in "
    "rotasına yapınca alice'e gidiyor",
    () async {
      final route = await bobClient
          .from('routes')
          .insert({
            'creator_id': bobClient.auth.currentUser!.id,
            'title': "Bob'un rotası",
            'mode': 'walk',
            'status': 'published',
            'geom': 'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
          })
          .select()
          .single();

      // Bob kendi rotasına kendi yorumunu yapar — kendine bildirim YOK.
      await bobClient.from('route_comments').insert({
        'route_id': route['id'],
        'author_id': bobClient.auth.currentUser!.id,
        'body': 'Kendi notum',
      });

      final bobNotifications = FirebaseNotificationAdapter(bobClient);
      final bobResult = await bobNotifications.listNotifications();
      expect(
        (bobResult as Ok<List<AppNotification>, NotificationFailure>).value,
        isEmpty,
      );

      // Alice, bob'un rotasına yorum yapar — bob'a bildirim GİTMELİ.
      await aliceClient.from('route_comments').insert({
        'route_id': route['id'],
        'author_id': aliceClient.auth.currentUser!.id,
        'body': 'Güzel rota!',
      });

      final bobResult2 = await bobNotifications.listNotifications();
      final list =
          (bobResult2 as Ok<List<AppNotification>, NotificationFailure>).value;
      expect(list, hasLength(1));
      expect(list.single.type, AppNotificationType.newComment);
      expect(list.single.routeId, route['id']);
    },
  );
}
