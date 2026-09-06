import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/discovery/application/discovery_providers.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/features/profile/application/profile_providers.dart';
import 'package:routes/features/route_detail/application/route_detail_providers.dart';
import 'package:routes/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fakeUser = AuthUser(id: 'test-user', email: 'test@example.com');

/// Sabit, zaten oturum açmış bir kullanıcı döndüren sahte port. Korumalı
/// ekranlar go_router'ın redirect guard'ının arkasında (bkz. app/router.dart)
/// — bu testler gerçek Supabase'e bağlanmadan oraya ulaşabilmek için bunu
/// kullanır.
final class _FakeSignedInAuthPort implements AuthPort {
  @override
  Stream<AuthUser?> authStateChanges() =>
      Stream.value(_fakeUser).asBroadcastStream();

  @override
  AuthUser? get currentUser => _fakeUser;

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithEmail({
    required String email,
    required String password,
  }) async => const Ok(_fakeUser);

  @override
  Future<Result<AuthUser, AuthFailure>> signUpWithEmail({
    required String email,
    required String password,
  }) async => const Ok(_fakeUser);

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithGoogle() async =>
      const Err(OAuthFailed());

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithApple() async =>
      const Err(OAuthFailed());

  @override
  Future<Result<void, AuthFailure>> signOut() async => const Ok(null);

  @override
  Future<Result<AuthUser, AuthFailure>> refreshSession() async =>
      const Ok(_fakeUser);
}

/// Konum izninin zaten verilmiş olduğunu varsayan sahte port — MapScreen'e
/// (izin ekranından geçerek) ulaşabilmek için.
final class _FakeGrantedLocationPort implements LocationPort {
  @override
  Future<LocationPermissionStatus> checkPermission() async =>
      const LocationPermissionGranted();

  @override
  Future<LocationPermissionStatus> requestPermission() async =>
      const LocationPermissionGranted();

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<LatLng> getCurrentPosition() async =>
      const LatLng(latitude: 41, longitude: 29);

  @override
  Stream<LatLng> positionStream() => const Stream.empty();
}

/// Faz 4, Sprint 4.5 — `notificationPortProvider`'ın gerçek implementasyonu
/// (`FirebaseNotificationAdapter`) `Supabase.instance.client`'a dokunuyor,
/// ki bu widget testlerinde HİÇ `Supabase.initialize()` çağrılmadığı için
/// fırlar (bkz. `_FakeGrantedLocationPort`'un AYNI gerekçeli deseni — gerçek
/// SDK adapter'ları widget testinde asla kullanılmaz). Tüm metotlar no-op.
final class _FakeNotificationPort implements NotificationPort {
  @override
  Future<Result<void, NotificationFailure>> registerDevice() async =>
      const Ok(null);

  @override
  Future<Result<void, NotificationFailure>> deregisterDevice() async =>
      const Ok(null);

  @override
  Future<Result<List<AppNotification>, NotificationFailure>>
  listNotifications() async => const Ok([]);

  @override
  Future<Result<void, NotificationFailure>> markAsRead({
    required String notificationId,
  }) async => const Ok(null);

  @override
  Stream<AppNotification> get onNotificationTapped => const Stream.empty();
}

/// Sabit (boş veya sabit) sonuç döndüren sahte port — Sprint 2.1'in keşif
/// ekranını `Supabase.instance.client`'ı hiç initialize etmeden (bu
/// testler main.dart'ı Supabase.initialize() ÇAĞIRMADAN pump ediyor)
/// test edebilmek için.
final class _FakeRoutesPort implements RoutesPort {
  _FakeRoutesPort(this._results, [this._details = const {}]);

  final List<RouteSummary> _results;
  final Map<String, RouteDetail> _details;

  /// Faz 4, Sprint 4.3 — `routeId` başına fotoğraf listesi, boş başlar.
  /// `addRouteMedia`/`deleteRouteMedia` bunu GERÇEKTEN güncelliyor —
  /// hiçbir mevcut test dolu bir galeri tohumlamıyor (bkz.
  /// "kendi rotasında fotoğraf galerisinin..." testinin dosya başı notu,
  /// `Image.network` bu ortamda gerçek bir ağ isteği attığından kırılgan
  /// olurdu), ama ekleme/silme akışının kendisi yine de gerçekçi kalsın
  /// diye sabit `Ok([])` yerine bu şekilde tutuluyor.
  final Map<String, List<RouteMedia>> _media = {};

  @override
  Future<Result<List<RouteSummary>, RoutesFailure>> discoverRoutes({
    required LatLng near,
    TravelMode? mode,
    Set<RouteCategory> categories = const {},
    double radiusM = 15000,
    int limit = 20,
    DiscoverRoutesCursor? cursor,
  }) async {
    final filtered = _results.where((route) {
      if (mode != null && route.mode != mode) return false;
      if (categories.isNotEmpty && !categories.any(route.categories.contains)) {
        return false;
      }
      return true;
    }).toList();
    return Ok(filtered);
  }

  @override
  Future<Result<RouteDetail, RoutesFailure>> getRouteDetail({
    required String routeId,
  }) async {
    final detail = _details[routeId];
    return detail == null ? const Err(RouteNotFound()) : Ok(detail);
  }

  @override
  Future<Result<List<RouteListItem>, RoutesFailure>> getUserRoutes({
    required String userId,
    int limit = 20,
    UserRoutesCursor? cursor,
  }) async => const Ok([]);

  @override
  Future<Result<void, RoutesFailure>> recordRouteView({
    required String routeId,
  }) async => const Ok(null);

  @override
  Future<Result<List<RouteSummary>, RoutesFailure>> getFollowingFeed({
    required LatLng near,
    int limit = 20,
    UserRoutesCursor? cursor,
  }) async => const Ok([]);

  @override
  Future<Result<List<RouteMedia>, RoutesFailure>> getRouteMedia({
    required String routeId,
  }) async => Ok(_media[routeId] ?? const []);

  @override
  Future<Result<RouteMedia, RoutesFailure>> addRouteMedia({
    required String routeId,
    required List<int> bytes,
    required String fileExtension,
  }) async {
    final list = _media.putIfAbsent(routeId, () => []);
    final added = RouteMedia(
      id: 'media-${list.length}',
      url: 'https://example.test/photo-${list.length}.jpg',
      sortOrder: list.length,
    );
    list.add(added);
    return Ok(added);
  }

  @override
  Future<Result<void, RoutesFailure>> deleteRouteMedia({
    required String mediaId,
  }) async {
    for (final list in _media.values) {
      list.removeWhere((item) => item.id == mediaId);
    }
    return const Ok(null);
  }

  @override
  Future<Result<List<AiDraftRoute>, RoutesFailure>> listAiDrafts() async =>
      const Ok([]);

  @override
  Future<Result<void, RoutesFailure>> moderateAiDraft({
    required String routeId,
    required bool approve,
  }) async => const Ok(null);

  @override
  Future<Result<void, RoutesFailure>> publishRoute({
    required String routeId,
  }) async => const Ok(null);

  @override
  Future<Result<void, RoutesFailure>> deleteRoute({
    required String routeId,
  }) async => const Ok(null);
}

/// Sabit/değiştirilebilir yıldız+yorum durumu döndüren sahte port —
/// `RouteDetailScreen`'i (Sprint 2.2) gerçek Supabase'e bağlanmadan test
/// edebilmek için.
final class _FakeSocialPort implements SocialPort {
  _FakeSocialPort({List<RouteComment> comments = const []})
    : comments = [...comments];

  bool starred = false;
  List<RouteComment> comments;

  @override
  Future<Result<bool, SocialFailure>> isRouteStarredByMe({
    required String routeId,
  }) async => Ok(starred);

  @override
  Future<Result<void, SocialFailure>> starRoute({
    required String routeId,
  }) async {
    starred = true;
    return const Ok(null);
  }

  @override
  Future<Result<void, SocialFailure>> unstarRoute({
    required String routeId,
  }) async {
    starred = false;
    return const Ok(null);
  }

  @override
  Future<Result<List<RouteComment>, SocialFailure>> listComments({
    required String routeId,
  }) async => Ok(comments);

  @override
  Future<Result<RouteComment, SocialFailure>> addComment({
    required String routeId,
    required String body,
  }) async {
    final comment = RouteComment(
      id: 'comment-${comments.length}',
      routeId: routeId,
      authorId: _fakeUser.id,
      authorUsername: 'test',
      body: body,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    comments = [...comments, comment];
    return Ok(comment);
  }

  @override
  Future<Result<void, SocialFailure>> deleteComment({
    required String commentId,
  }) async {
    comments = [
      for (final comment in comments)
        if (comment.id != commentId) comment,
    ];
    return const Ok(null);
  }

  @override
  Future<Result<void, SocialFailure>> reportContent({
    required ReportTargetType targetType,
    required String targetId,
    required String reason,
  }) async => const Ok(null);

  @override
  Future<Result<void, SocialFailure>> blockUser({
    required String userId,
  }) async => const Ok(null);

  @override
  Future<Result<void, SocialFailure>> unblockUser({
    required String userId,
  }) async => const Ok(null);

  bool following = false;

  @override
  Future<Result<void, SocialFailure>> followUser({
    required String userId,
  }) async {
    following = true;
    return const Ok(null);
  }

  @override
  Future<Result<void, SocialFailure>> unfollowUser({
    required String userId,
  }) async {
    following = false;
    return const Ok(null);
  }

  @override
  Future<Result<bool, SocialFailure>> isFollowing({
    required String userId,
  }) async => Ok(following);

  @override
  Future<Result<List<FollowedUser>, SocialFailure>> listFollowers({
    required String userId,
    int limit = 20,
    UserRoutesCursor? cursor,
  }) async => const Ok([]);

  @override
  Future<Result<List<FollowedUser>, SocialFailure>> listFollowing({
    required String userId,
    int limit = 20,
    UserRoutesCursor? cursor,
  }) async => const Ok([]);

  @override
  Future<Result<List<ModeratorReport>, SocialFailure>> listReports() async =>
      const Ok([]);

  @override
  Future<Result<void, SocialFailure>> updateReportStatus({
    required String reportId,
    required ReportStatus status,
  }) async => const Ok(null);
}

/// Sabit bir profil döndüren sahte port — `ProfileScreen`'i (Sprint 2.3)
/// gerçek Supabase'e bağlanmadan test edebilmek için.
final class _FakeProfilePort implements ProfilePort {
  _FakeProfilePort(this._profile);

  Profile _profile;

  @override
  Future<Result<Profile, ProfileFailure>> getProfile({
    required String userId,
  }) async => Ok(_profile);

  @override
  Future<Result<void, ProfileFailure>> updateProfile({
    required String displayName,
  }) async {
    _profile = _profile.copyWith(displayName: displayName);
    return const Ok(null);
  }

  @override
  Future<Result<String, ProfileFailure>> uploadAvatar({
    required List<int> bytes,
    required String fileExtension,
  }) async {
    const fakeUrl = 'https://example.test/avatar.jpg';
    _profile = _profile.copyWith(avatarUrl: fakeUrl);
    return const Ok(fakeUrl);
  }

  @override
  Future<Result<void, ProfileFailure>> setModerator({
    required String userId,
    required bool isModerator,
  }) async {
    if (userId != _profile.id) return const Err(ProfileNotFound());
    _profile = _profile.copyWith(isModerator: isModerator);
    return const Ok(null);
  }
}

void main() {
  Future<Widget> buildAuthenticatedApp({
    List<RouteSummary> discoveryResults = const [],
    Map<String, RouteDetail> routeDetails = const {},
    _FakeSocialPort? socialPort,
    Profile? profile,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    return ProviderScope(
      overrides: [
        authPortProvider.overrideWithValue(_FakeSignedInAuthPort()),
        locationPortProvider.overrideWithValue(_FakeGrantedLocationPort()),
        routesPortProvider.overrideWithValue(
          _FakeRoutesPort(discoveryResults, routeDetails),
        ),
        socialPortProvider.overrideWithValue(socialPort ?? _FakeSocialPort()),
        profilePortProvider.overrideWithValue(
          _FakeProfilePort(
            profile ??
                Profile(
                  id: _fakeUser.id,
                  username: 'test_user',
                  displayName: 'Test User',
                  avatarUrl: null,
                  followerCount: 0,
                  followingCount: 0,
                  isModerator: false,
                ),
          ),
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
        notificationPortProvider.overrideWithValue(_FakeNotificationPort()),
      ],
      child: const MyApp(),
    );
  }

  testWidgets(
    'oturum + konum izni olunca haritaya ulaşılır, "beni ortala" görünür '
    '(Sprint 1.2)',
    (tester) async {
      await tester.pumpWidget(await buildAuthenticatedApp());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.my_location), findsOneWidget);
    },
  );

  testWidgets(
    'harita ekranındaki "keşfet" düğmesi keşif ekranını açar, sonuç yoksa '
    'boş durumu gösterir, filtre çipine dokunmak çökmez (Sprint 2.1)',
    (tester) async {
      // l10n string'lerini sınadığımız için (route title gibi
      // lokale-bağımsız bir şey değil) locale'i açıkça sabitliyoruz — bkz.
      // aşağıdaki "Türkçe (varsayılan)" testinin aynı gerekçeli notu.
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(await buildAuthenticatedApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.explore));
      await tester.pumpAndSettle();

      expect(find.text('Keşfet'), findsWidgets);
      expect(find.text('Bu filtrelerle rota bulunamadı'), findsOneWidget);

      // Bir mod çip'ine dokunmak (filtreyi değiştirip yeniden sorgulamak)
      // widget ağacını çökertmemeli.
      await tester.tap(find.text('Yürüyüş'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      // Bir mesafe çip'ine dokunmak (backlog: "discover_routes sabit 15km
      // arama yarıçapı") de aynı şekilde çökertmemeli.
      await tester.tap(find.text('30 km'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'harita ekranındaki "akış" düğmesi takip akışını açar, kimseyi takip '
    'etmiyorsa boş durumu gösterir (Faz 4, Sprint 4.2)',
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(await buildAuthenticatedApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.dynamic_feed));
      await tester.pumpAndSettle();

      expect(find.text('Akış'), findsWidgets);
      expect(
        find.text(
          'Henüz kimseyi takip etmiyorsun ya da takip ettiklerin hiç '
          'rota paylaşmadı',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'keşif ekranı gerçek bir sonucu kart olarak gösterir (Sprint 2.1)',
    (tester) async {
      await tester.pumpWidget(
        await buildAuthenticatedApp(
          discoveryResults: [
            RouteSummary(
              id: 'route-1',
              title: 'Test rotası',
              categories: const [RouteCategory.nature],
              mode: TravelMode.walk,
              lengthM: 1200,
              estDurationS: 900,
              elevationGainM: 30,
              starCount: 0,
              commentCount: 0,
              completionCount: 0,
              distanceM: 250,
              previewGeoJson: '{}',
              hotness: 0,
              finalScore: 0,
              createdAt: DateTime(2026),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.explore));
      await tester.pumpAndSettle();

      expect(find.text('Test rotası'), findsOneWidget);
    },
  );

  testWidgets('keşif kartına dokunmak rota detayını açar, yıldızlamak ve yorum '
      'eklemek çökmez (Sprint 2.2)', (tester) async {
    tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

    final summary = RouteSummary(
      id: 'route-1',
      title: 'Test rotası',
      categories: const [RouteCategory.nature],
      mode: TravelMode.walk,
      lengthM: 1200,
      estDurationS: 900,
      elevationGainM: 30,
      starCount: 0,
      commentCount: 0,
      completionCount: 0,
      distanceM: 250,
      previewGeoJson: '{}',
      hotness: 0,
      finalScore: 0,
      createdAt: DateTime(2026),
    );

    await tester.pumpWidget(
      await buildAuthenticatedApp(
        discoveryResults: [summary],
        routeDetails: {
          'route-1': RouteDetail(
            id: 'route-1',
            creatorId: 'someone-else',
            creatorUsername: 'someone_else',
            title: 'Test rotası',
            description: 'Açıklama metni',
            status: RouteStatus.published,
            categories: const [RouteCategory.nature],
            mode: TravelMode.walk,
            lengthM: 1200,
            estDurationS: 900,
            elevationGainM: 30,
            starCount: 0,
            commentCount: 0,
            completionCount: 0,
            createdAt: DateTime(2026),
          ),
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.explore));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Test rotası'));
    await tester.pumpAndSettle();

    expect(find.text('Açıklama metni'), findsOneWidget);
    expect(find.text('Henüz yorum yok'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.star_border));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.star), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextField).last, 'harika rota!');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(find.text('harika rota!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'kendi rotasında fotoğraf galerisinin "ekle" karesi görünür, '
    'başkasının rotasında görünmez (Faz 4, Sprint 4.3)',
    (tester) async {
      // Bilerek HİÇ fotoğraf tohumlanmadı (boş `routeMedia`) —
      // `Image.network` gerçek bir ağ isteği attığından (bu test
      // ortamında her zaman 400 ile reddedilir, bkz. `file_picker`
      // testlerinin de AYNI sebeple GPX seçiciyi hiç tıklamaması)
      // dolu bir galeriyi widget testinde doğrulamak kırılgan olurdu —
      // `isOwner`'a göre SADECE "ekle" karesinin görünürlüğü test ediliyor.
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      final summary = RouteSummary(
        id: 'route-1',
        title: 'Test rotası',
        categories: const [RouteCategory.nature],
        mode: TravelMode.walk,
        lengthM: 1200,
        estDurationS: 900,
        elevationGainM: 30,
        starCount: 0,
        commentCount: 0,
        completionCount: 0,
        distanceM: 250,
        previewGeoJson: '{}',
        hotness: 0,
        finalScore: 0,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        await buildAuthenticatedApp(
          discoveryResults: [summary],
          routeDetails: {
            'route-1': RouteDetail(
              id: 'route-1',
              // Kendi rotası — "ekle" karesi SADECE bu durumda görünür
              // (bkz. `_PhotoGallery`'nin `isOwner` doc'u).
              creatorId: _fakeUser.id,
              creatorUsername: 'test_user',
              title: 'Test rotası',
              description: null,
              // Yayınlanmış — bu test "Yayınla" butonunu DEĞİL, fotoğraf
              // galerisinin "ekle" karesini test ediyor (ayrı bir test
              // draft+kendi rotası kombinasyonunu kapsıyor, aşağıda).
              status: RouteStatus.published,
              categories: const [RouteCategory.nature],
              mode: TravelMode.walk,
              lengthM: 1200,
              estDurationS: 900,
              elevationGainM: 30,
              starCount: 0,
              commentCount: 0,
              completionCount: 0,
              createdAt: DateTime(2026),
            ),
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.explore));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Test rotası'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.add_a_photo), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'kendi TASLAK rotasında "Yayınla" butonu görünür, dokununca yayınlanır '
    've buton kaybolur — başkasının taslağında hiç görünmez',
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      final summary = RouteSummary(
        id: 'route-1',
        title: 'Taslak rotam',
        categories: const [RouteCategory.nature],
        mode: TravelMode.walk,
        lengthM: 1200,
        estDurationS: 900,
        elevationGainM: 30,
        starCount: 0,
        commentCount: 0,
        completionCount: 0,
        distanceM: 250,
        previewGeoJson: '{}',
        hotness: 0,
        finalScore: 0,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        await buildAuthenticatedApp(
          discoveryResults: [summary],
          routeDetails: {
            'route-1': RouteDetail(
              id: 'route-1',
              creatorId: _fakeUser.id,
              creatorUsername: 'test_user',
              title: 'Taslak rotam',
              description: null,
              status: RouteStatus.draft,
              categories: const [RouteCategory.nature],
              mode: TravelMode.walk,
              lengthM: 1200,
              estDurationS: 900,
              elevationGainM: 30,
              starCount: 0,
              commentCount: 0,
              completionCount: 0,
              createdAt: DateTime(2026),
            ),
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.explore));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Taslak rotam'));
      await tester.pumpAndSettle();

      expect(find.text('Yayınla'), findsOneWidget);
      await tester.tap(find.text('Yayınla'));
      await tester.pumpAndSettle();

      // `_FakeRoutesPort.publishRoute` her zaman Ok döner — controller
      // yerinde `detail.status`'u `published`'e günceller, buton bir
      // daha görünmemeli.
      expect(find.text('Yayınla'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'harita ekranındaki "profilim" düğmesi kendi profilini açar, rota '
    'yoksa boş durumu gösterir (Sprint 2.3)',
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(await buildAuthenticatedApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.person));
      await tester.pumpAndSettle();

      // AppBar başlığında VE gövde başlığında görünür (bkz.
      // ProfileScreen), tek widget değil.
      expect(find.text('Test User'), findsWidgets);
      expect(find.text('@test_user'), findsOneWidget);
      expect(find.text('Henüz rota yok'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'kendi profilinde düzenle ikonuna dokunmak, adı değiştirip kaydetmek '
    'yeni adı gösterir (backlog: profil düzenleme ekranı)',
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(await buildAuthenticatedApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.person));
      await tester.pumpAndSettle();

      // Kendi profili olduğu için düzenle ikonu görünmeli.
      expect(find.byIcon(Icons.edit), findsOneWidget);
      await tester.tap(find.byIcon(Icons.edit));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Yeni İsim');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(find.text('Yeni İsim'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'moderatör OLMAYAN kendi profilinde moderasyon ikonu görünmez '
    '(Faz 4, Sprint 4.4)',
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      // Varsayılan profil isModerator: false — ikon HİÇ görünmemeli.
      await tester.pumpWidget(await buildAuthenticatedApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.person));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.shield_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'moderatör kendi profilinde moderasyon ikonu görünür ve kuyruğu '
    'açar (Faz 4, Sprint 4.4)',
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(
        await buildAuthenticatedApp(
          profile: const Profile(
            id: 'test-user',
            username: 'test_user',
            displayName: 'Test User',
            avatarUrl: null,
            followerCount: 0,
            followingCount: 0,
            isModerator: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.person));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.shield_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Moderasyon kuyruğu'), findsWidgets);
      expect(find.text('Kuyrukta rapor yok'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'moderatör OLMAYAN kendi profilinde AI taslakları ikonu görünmez '
    "(Faz 5, Sprint 5.4'ün tamamlanışı)",
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(await buildAuthenticatedApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.person));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'moderatör kendi profilinde AI taslakları ikonu görünür ve ekranı '
    "açar (Faz 5, Sprint 5.4'ün tamamlanışı)",
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(
        await buildAuthenticatedApp(
          profile: const Profile(
            id: 'test-user',
            username: 'test_user',
            displayName: 'Test User',
            avatarUrl: null,
            followerCount: 0,
            followingCount: 0,
            isModerator: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.person));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.auto_awesome_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
      await tester.pumpAndSettle();

      expect(find.text('AI taslakları'), findsWidgets);
      expect(find.text('İncelenecek AI taslağı yok'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'başkasının profilinde takip et düğmesine dokunmak takibe geçer, '
    'takipçi sayısı artar (Faz 4, Sprint 4.1)',
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      // `_FakeProfilePort.getProfile` istenen userId'yi YOKSAYIP her
      // zaman kurucuya verilen profili döndürüyor (bkz. o sınıfın kendi
      // basitliği) — bu yüzden "profilim" düğmesiyle açılan ekranın
      // İÇERİĞİ, id'si signed-in kullanıcıdan (`_fakeUser.id`) FARKLI bir
      // profil olunca `isOwnProfile` GERÇEKTEN false hesaplanıyor, ayrı
      // bir "/profile/:id" navigasyon yolu kurmaya gerek kalmadan takip
      // butonunu test edebiliyoruz.
      await tester.pumpWidget(
        await buildAuthenticatedApp(
          profile: const Profile(
            id: 'someone-else-id',
            username: 'someone_else',
            displayName: 'Someone Else',
            avatarUrl: null,
            followerCount: 0,
            followingCount: 0,
            isModerator: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.person));
      await tester.pumpAndSettle();

      // Başkasının profili olduğu için düzenle ikonu YOK, takip düğmesi VAR.
      expect(find.byIcon(Icons.edit), findsNothing);
      expect(find.text('0 takipçi'), findsOneWidget);
      expect(find.text('Takip et'), findsOneWidget);

      await tester.tap(find.text('Takip et'));
      await tester.pumpAndSettle();

      expect(find.text('Takibi bırak'), findsOneWidget);
      expect(find.text('1 takipçi'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Takibi bırak'));
      await tester.pumpAndSettle();

      expect(find.text('Takip et'), findsOneWidget);
      expect(find.text('0 takipçi'), findsOneWidget);
    },
  );

  testWidgets(
    'profildeki takipçi/takip sayısına dokunmak liste ekranını açar '
    '(backlog: Faz 4, Sprint 4.1 — takipçi/takip edilen listesi)',
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(await buildAuthenticatedApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.person));
      await tester.pumpAndSettle();

      await tester.tap(find.text('0 takipçi'));
      await tester.pumpAndSettle();

      // `_FakeSocialPort.listFollowers` her zaman boş liste döndürüyor
      // (bkz. o sınıfın kendi basitliği) — bu yüzden boş durum metnini
      // görmek, ekranın GERÇEKTEN `SocialPort.listFollowers`'ı çağırıp
      // sonucu render ettiğini kanıtlıyor.
      expect(find.text('Takipçiler'), findsOneWidget);
      expect(find.text('Henüz takipçi yok'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // `pageBack()` Material'a özgü bir geri butonu bekliyor —
      // `_MaterialApp`'in test ortamındaki hedef platformu Cupertino'ya
      // çözümlenebiliyor, bu yüzden AppBar'ın kendi (platform-bağımsız)
      // geri butonunu doğrudan `Icons.arrow_back` ile hedefliyoruz.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      await tester.tap(find.text('0 takip'));
      await tester.pumpAndSettle();

      expect(find.text('Takip edilenler'), findsOneWidget);
      expect(find.text('Henüz kimse takip edilmiyor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'metin ölçeği %200 iken harita/keşif/rota detayı/profil ekranları '
    'taşmadan render ediliyor (Sprint 2.4, Prensip 6)',
    (tester) async {
      tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
      );

      final summary = RouteSummary(
        id: 'route-1',
        title: 'Çok uzun bir rota başlığı — taşma testinde gerçekten zorlasın',
        categories: const [RouteCategory.nature],
        mode: TravelMode.walk,
        lengthM: 1200,
        estDurationS: 900,
        elevationGainM: 30,
        starCount: 3,
        commentCount: 1,
        completionCount: 0,
        distanceM: 250,
        previewGeoJson: '{}',
        hotness: 0,
        finalScore: 0,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        await buildAuthenticatedApp(
          discoveryResults: [summary],
          routeDetails: {
            'route-1': RouteDetail(
              id: 'route-1',
              creatorId: 'someone-else',
              creatorUsername: 'someone_else',
              title: summary.title,
              description:
                  'Uzun bir açıklama metni, satır sarmayı zorlamak için '
                  'yeterince kelime içeriyor.',
              status: RouteStatus.published,
              categories: const [RouteCategory.nature],
              mode: TravelMode.walk,
              lengthM: 1200,
              estDurationS: 900,
              elevationGainM: 30,
              starCount: 3,
              commentCount: 1,
              completionCount: 0,
              createdAt: DateTime(2026),
            ),
          },
          socialPort: _FakeSocialPort(
            comments: [
              RouteComment(
                id: 'comment-1',
                routeId: 'route-1',
                authorId: 'someone-else',
                authorUsername: 'someone_else',
                body: 'Bu da taşma testine katkı sağlayan bir yorum metni.',
                createdAt: DateTime(2026),
                updatedAt: DateTime(2026),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Harita -> keşif.
      await tester.tap(find.byIcon(Icons.explore));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Keşif -> rota detayı.
      await tester.tap(find.text(summary.title).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Rota detayı -> profil (yazar linki).
      await tester.tap(find.text('@someone_else').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Türkçe (varsayılan) l10n metinleri render ediliyor', (
    tester,
  ) async {
    // localeResolutionCallback'i gerçekten sınamak için burada açıkça tr'ye
    // sabitliyoruz. WidgetsApp locale çözümlemesini
    // `platformDispatcher.locales` (çoğul) listesinden yapıyor, `.locale`
    // (tekil) değil — o yüzden `localesTestValue` gerekiyor.
    tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(await buildAuthenticatedApp());
    await tester.pumpAndSettle();

    expect(find.byTooltip('Beni ortala'), findsOneWidget);
  });

  testWidgets("Desteklenmeyen cihaz dili İngilizce'ye düşer", (tester) async {
    // fr desteklenen bir dil değil (sadece tr/en) — localeResolutionCallback
    // sessizce tr'ye değil, açıkça en'e düşmeli.
    tester.binding.platformDispatcher.localesTestValue = const [Locale('fr')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(await buildAuthenticatedApp());
    await tester.pumpAndSettle();

    expect(find.byTooltip('Center on me'), findsOneWidget);
    expect(find.byTooltip('Beni ortala'), findsNothing);
  });
}
