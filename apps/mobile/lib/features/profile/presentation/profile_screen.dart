import 'dart:async';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/profile/application/profile_providers.dart';
import 'package:routes/features/profile/application/profile_state.dart';
import 'package:routes/features/profile/presentation/profile_failure_l10n.dart';
import 'package:routes/features/route_detail/presentation/social_failure_l10n.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Profil ekranı (Sprint 2.3) — profil bilgisi + kullanıcının rotaları.
/// RLS'in kendisi doğru görünürlüğü sağlıyor: kendi profilin taslakları
/// dahil gösterir, başkasının profili sadece yayınlanmışları (bkz.
/// `RoutesPort.getUserRoutes`'un kendi doc'u) — bu ekran bilerek hiçbir
/// ek filtre uygulamıyor.
final class ProfileScreen extends ConsumerWidget {
  /// [userId] için bir profil ekranı oluşturur.
  const ProfileScreen({required this.userId, super.key});

  /// Gösterilecek profilin kullanıcı kimliği.
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(profileControllerProvider(userId));
    final profile = state.profile;
    final controller = ref.read(profileControllerProvider(userId).notifier);
    final myUserId = ref.read(authPortProvider).currentUser?.id;
    // Backlog: "Moderatör atama/kaldırma için bir admin aracı yok" —
    // ÇAĞIRANIN kendi moderatör durumunu bilmek için kendi profilini de
    // (family'nin AYNI provider'ı, `myUserId` anahtarıyla) izliyoruz.
    // Kendi profilini görüntülerken bu ZATEN `state` ile AYNI örnek
    // (Riverpod family anahtara göre tekilleştiriyor), ekstra bir istek
    // GEREKMEZ.
    final viewerIsModerator =
        myUserId != null &&
        (ref.watch(profileControllerProvider(myUserId)).profile?.isModerator ??
            false);

    // Faz 4, Sprint 4.1 — `RouteDetailScreen`'in `socialFailure` dinleme
    // deseninin AYNISI (bkz. o ekranın kendi `ref.listen` bloğu):
    // `toggleFollow` optimistic UI ile ÇALIŞIYOR, hata olduğunda state
    // sessizce geri alınıyor ama kullanıcı BİLGİLENDİRİLMELİ.
    ref.listen(profileControllerProvider(userId), (previous, next) {
      final failure = next.socialFailure;
      if (failure != null && failure != previous?.socialFailure) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(socialFailureMessage(l10n, failure))),
        );
      }
      // `toggleModerator`'ın hatası — SADECE profil zaten yüklüyken
      // anlamlı (ilk yükleme hatası ayrı bir tam-ekran durumda
      // gösteriliyor, aşağıda).
      final profileFailure = next.profileFailure;
      if (profileFailure != null &&
          profileFailure != previous?.profileFailure &&
          next.profile != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(profileFailureMessage(l10n, profileFailure))),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(profile?.displayName ?? profile?.username ?? ''),
        actions: [
          // Faz 4, Sprint 4.5 — bildirim kutusu SADECE kendi profilinde
          // anlamlı (başkasının bildirimini göremezsin, bkz.
          // `notifications_select_own` RLS'i).
          if (profile != null && profile.id == myUserId)
            IconButton(
              icon: const Icon(Icons.notifications_outlined),
              tooltip: l10n.notificationsTooltip,
              onPressed: () => context.push('/notifications'),
            ),
          // Faz 4, Sprint 4.4 — SADECE kendi profilinde VE moderatörken
          // görünür. Gerçek yetki kontrolü RLS'te (bkz.
          // ModerationScreen'in dosya başı doc'u), bu SADECE giriş
          // noktasını gizliyor.
          if (profile != null && profile.id == myUserId && profile.isModerator)
            IconButton(
              icon: const Icon(Icons.shield_outlined),
              tooltip: l10n.moderationTooltip,
              onPressed: () => context.push('/moderation'),
            ),
          // Faz 5, Sprint 5.4'ün tamamlanışı — AYNI görünürlük kuralı.
          if (profile != null && profile.id == myUserId && profile.isModerator)
            IconButton(
              icon: const Icon(Icons.auto_awesome_outlined),
              tooltip: l10n.aiDraftsTooltip,
              onPressed: () => context.push('/ai-drafts'),
            ),
        ],
      ),
      body: state.isLoadingProfile && profile == null
          ? const Center(child: CircularProgressIndicator())
          : state.profileFailure != null && profile == null
          ? Center(
              child: Text(profileFailureMessage(l10n, state.profileFailure!)),
            )
          : _ProfileBody(
              profile: profile!,
              state: state,
              l10n: l10n,
              isOwnProfile: profile.id == myUserId,
              viewerIsModerator: viewerIsModerator,
              onEditPressed: () =>
                  _showEditDialog(context, l10n, controller, profile),
              onAvatarPressed: () =>
                  _pickAndUploadAvatar(context, l10n, controller),
              onLoadMoreRoutes: controller.loadMoreRoutes,
              onFollowPressed: controller.toggleFollow,
              onToggleModeratorPressed: controller.toggleModerator,
            ),
    );
  }

  /// Backlog: "Avatar yükleme yok" — bir resim dosyası seçtirip
  /// `ProfileController.uploadAvatar`'a yükletir. `FileType.image`
  /// verildiğinde `file_picker` platformun kendi görsel seçicisini
  /// (Photos/Galeri) açar — GPX içe aktarmadaki
  /// `FileType.custom, allowedExtensions: ['gpx']` deseninden farklı,
  /// burada `image` zaten yerleşik bir tür (bkz. `FileType` enum'u).
  Future<void> _pickAndUploadAvatar(
    BuildContext context,
    AppLocalizations l10n,
    ProfileController controller,
  ) async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return;
    if (!context.mounted) return;

    final bytes = await file.readAsBytes();
    // Uzantı yoksa (bazı platformlarda `name` uzantısız gelebilir) 'jpg'
    // varsayılıyor — Content-Type/dosya adı için makul bir varsayılan,
    // görselin KENDİ baytları değişmiyor.
    final extension = p
        .extension(file.name)
        .replaceFirst('.', '')
        .toLowerCase();
    if (!context.mounted) return;

    final result = await controller.uploadAvatar(
      bytes: bytes,
      fileExtension: extension.isEmpty ? 'jpg' : extension,
    );
    if (!context.mounted) return;
    if (!result.isOk) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(profileFailureMessage(l10n, result.failureOrNull!)),
        ),
      );
    }
  }

  void _showEditDialog(
    BuildContext context,
    AppLocalizations l10n,
    ProfileController controller,
    Profile profile,
  ) {
    final nameController = TextEditingController(
      text: profile.displayName ?? '',
    );
    unawaited(
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.profileEditDialogTitle),
          content: TextField(
            controller: nameController,
            decoration: InputDecoration(hintText: l10n.profileEditNameHint),
            autofocus: true,
          ),
          actions: [
            WfButton.text(
              label: l10n.commonCancel,
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            WfButton.primary(
              label: l10n.commonSave,
              onPressed: () async {
                final value = nameController.text.trim();
                if (value.isEmpty) return;
                Navigator.of(dialogContext).pop();
                final result = await controller.saveDisplayName(value);
                if (!context.mounted) return;
                if (!result.isOk) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        profileFailureMessage(l10n, result.failureOrNull!),
                      ),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

final class _ProfileBody extends StatelessWidget {
  const _ProfileBody({
    required this.profile,
    required this.state,
    required this.l10n,
    required this.isOwnProfile,
    required this.viewerIsModerator,
    required this.onEditPressed,
    required this.onAvatarPressed,
    required this.onLoadMoreRoutes,
    required this.onFollowPressed,
    required this.onToggleModeratorPressed,
  });

  final Profile profile;
  final ProfileState state;
  final AppLocalizations l10n;

  /// `true` ise (görüntülenen profil çağıranın kendisiyse) isim yanında
  /// bir düzenleme ikonu gösterilir.
  final bool isOwnProfile;

  /// Düzenleme ikonuna dokunulduğunda çağrılır — sadece [isOwnProfile]
  /// `true` iken kullanılır.
  final VoidCallback onEditPressed;

  /// Backlog: "Avatar yükleme yok" — SADECE [isOwnProfile] `true` iken
  /// kullanılır, avatar üzerine dokunulduğunda çağrılır.
  final VoidCallback onAvatarPressed;

  /// Backlog: "Profildeki rota listesi sayfalanmıyor" —
  /// `DiscoveryScreen`'in AYNI gerekçeli deseni, bkz.
  /// `ProfileController.loadMoreRoutes`.
  final VoidCallback onLoadMoreRoutes;

  /// Faz 4, Sprint 4.1 — takip et/takipten çık düğmesine dokunulduğunda
  /// çağrılır. SADECE `isOwnProfile == false` iken gösterilir (kendi
  /// profilinde takip butonu ANLAMSIZ — kendini takip etmek zaten
  /// `follows_check` kısıtıyla engelleniyor).
  final VoidCallback onFollowPressed;

  /// `true` ise (çağıran bir moderatörse VE bu BAŞKASININ profiliyse)
  /// bir "moderatör yap/kaldır" düğmesi gösterilir — backlog: "Moderatör
  /// atama/kaldırma için bir admin aracı yok". Gerçek yetki kontrolü
  /// SUNUCU tarafında (`profiles_update_role_moderator` RLS'i) — bu
  /// SADECE giriş noktasını gizliyor (`ModerationScreen` girişinin AYNI
  /// felsefesi).
  final bool viewerIsModerator;

  /// Moderatör yap/kaldır düğmesine dokunulduğunda çağrılır.
  final VoidCallback onToggleModeratorPressed;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(WfSpacing.md),
      children: [
        Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundImage: profile.avatarUrl != null
                      ? NetworkImage(profile.avatarUrl!)
                      : null,
                  child: profile.avatarUrl == null
                      ? const Icon(Icons.person, size: 32)
                      : null,
                ),
                if (isOwnProfile)
                  Positioned(
                    // `IconButton`'ın Material VARSAYILAN 48dp dokunma
                    // hedefi BİLEREK küçültülmedi (Sprint 2.4'ün "hiçbir
                    // yerde custom minimumSize/constraints override'ı yok"
                    // ilkesi, bkz. CLAUDE.md §... erişilebilirlik denetimi)
                    // — görsel rozet küçük olsun diye burada bir istisna
                    // açmak, o denetimde doğrulanan siteye-geneli garantiyi
                    // bozardı. Konumlandırma bu yüzden -12 (yarım buton
                    // taşması) yerine dokunma hedefinin TAMAMININ avatarın
                    // dışına, örtüşmeden oturacağı şekilde ayarlandı.
                    right: -16,
                    bottom: -16,
                    child: Material(
                      color: Theme.of(context).colorScheme.primary,
                      shape: const CircleBorder(),
                      child: IconButton(
                        icon: const Icon(Icons.camera_alt, size: 20),
                        color: Theme.of(context).colorScheme.onPrimary,
                        tooltip: l10n.profileAvatarUploadTooltip,
                        onPressed: onAvatarPressed,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: WfSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (profile.displayName != null)
                        Flexible(
                          child: Text(
                            profile.displayName!,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      if (isOwnProfile)
                        IconButton(
                          icon: const Icon(Icons.edit),
                          tooltip: l10n.profileEditTooltip,
                          onPressed: onEditPressed,
                        ),
                    ],
                  ),
                  Text(
                    '@${profile.username}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: WfSpacing.sm),
                  Row(
                    children: [
                      // Backlog: "Takipçi/takip edilen LİSTESİ ekranı yok" —
                      // sayı metinleri artık `FollowListScreen`'e gidiyor.
                      // `InkWell` (Material 48dp dokunma hedefi VARSAYILAN
                      // — Sprint 2.4'ün "custom minimumSize/constraints
                      // override'ı yok" ilkesi burada da korunuyor).
                      InkWell(
                        onTap: () =>
                            context.push('/profile/${profile.id}/followers'),
                        child: Text(
                          l10n.profileFollowerCount(profile.followerCount),
                        ),
                      ),
                      const SizedBox(width: WfSpacing.md),
                      InkWell(
                        onTap: () =>
                            context.push('/profile/${profile.id}/following'),
                        child: Text(
                          l10n.profileFollowingCount(profile.followingCount),
                        ),
                      ),
                    ],
                  ),
                  if (!isOwnProfile) ...[
                    const SizedBox(height: WfSpacing.sm),
                    if (state.isFollowing)
                      WfButton.secondary(
                        label: l10n.profileUnfollowButton,
                        onPressed: state.isTogglingFollow
                            ? null
                            : onFollowPressed,
                      )
                    else
                      WfButton.primary(
                        label: l10n.profileFollowButton,
                        onPressed: state.isTogglingFollow
                            ? null
                            : onFollowPressed,
                      ),
                    if (viewerIsModerator) ...[
                      const SizedBox(height: WfSpacing.sm),
                      WfButton.secondary(
                        label: profile.isModerator
                            ? l10n.profileRemoveModeratorButton
                            : l10n.profileMakeModeratorButton,
                        onPressed: state.isTogglingModerator
                            ? null
                            : onToggleModeratorPressed,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
        const Divider(height: WfSpacing.xl),
        if (state.isLoadingRoutes && state.routes.isEmpty)
          const Center(child: CircularProgressIndicator())
        else if (state.routes.isEmpty)
          Text(l10n.profileNoRoutes)
        else
          for (final route in state.routes) ...[
            InkWell(
              onTap: () => context.push('/route/${route.id}'),
              child: WfCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(route.title),
                          Text(
                            formatDistance(route.lengthM),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (route.status != RouteStatus.published)
                      WfChip(label: l10n.profileDraftBadge),
                  ],
                ),
              ),
            ),
            const SizedBox(height: WfSpacing.sm),
          ],
        if (state.routes.isNotEmpty && state.hasMoreRoutes)
          Center(
            child: state.isLoadingMoreRoutes
                ? const Padding(
                    padding: EdgeInsets.all(WfSpacing.md),
                    child: CircularProgressIndicator(),
                  )
                : TextButton(
                    onPressed: onLoadMoreRoutes,
                    child: Text(l10n.discoveryLoadMore),
                  ),
          ),
      ],
    );
  }
}
