import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:routes/features/profile/application/profile_providers.dart';
import 'package:routes/features/profile/application/profile_state.dart';
import 'package:routes/features/profile/presentation/profile_failure_l10n.dart';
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

    return Scaffold(
      appBar: AppBar(
        title: Text(profile?.displayName ?? profile?.username ?? ''),
      ),
      body: state.isLoadingProfile && profile == null
          ? const Center(child: CircularProgressIndicator())
          : state.profileFailure != null && profile == null
          ? Center(
              child: Text(profileFailureMessage(l10n, state.profileFailure!)),
            )
          : _ProfileBody(profile: profile!, state: state, l10n: l10n),
    );
  }
}

final class _ProfileBody extends StatelessWidget {
  const _ProfileBody({
    required this.profile,
    required this.state,
    required this.l10n,
  });

  final Profile profile;
  final ProfileState state;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(WfSpacing.md),
      children: [
        Row(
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
            const SizedBox(width: WfSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (profile.displayName != null)
                    Text(
                      profile.displayName!,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  Text(
                    '@${profile.username}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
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
      ],
    );
  }
}
