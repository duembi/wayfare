import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:routes/features/follow_list/application/follow_list_providers.dart';
import 'package:routes/features/follow_list/application/follow_list_state.dart';
import 'package:routes/features/route_detail/presentation/social_failure_l10n.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Takipçi/takip edilen liste ekranı (backlog: "Faz 4, Sprint 4.1 —
/// Takipçi/takip edilen LİSTESİ ekranı yok") — `follows_select_all`
/// RLS'inin (bkz. `0010_follows.sql`) zaten herkese açık olduğu, sadece
/// UI'ı eksik olan bilgiyi gösterir. Bir satıra dokunmak `ProfileScreen`'e
/// gider — kendi listesi kendi takip düğmesini zaten taşıyor, burada
/// AYRICA bir takip/takipten çık düğmesi YOK (bilerek minimal: liste
/// SADECE gezinme, mevcut profil ekranının tekrarı olmasın diye).
final class FollowListScreen extends ConsumerWidget {
  /// [args] için bir liste ekranı oluşturur.
  const FollowListScreen({required this.args, super.key});

  /// Hangi kullanıcının hangi listesi.
  final FollowListArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(followListControllerProvider(args));
    final controller = ref.read(followListControllerProvider(args).notifier);

    final title = switch (args.mode) {
      FollowListMode.followers => l10n.followListFollowersTitle,
      FollowListMode.following => l10n.followListFollowingTitle,
    };
    final emptyHint = switch (args.mode) {
      FollowListMode.followers => l10n.followListEmptyFollowers,
      FollowListMode.following => l10n.followListEmptyFollowing,
    };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: _FollowList(
        state: state,
        l10n: l10n,
        emptyHint: emptyHint,
        onLoadMore: controller.loadMore,
      ),
    );
  }
}

final class _FollowList extends StatelessWidget {
  const _FollowList({
    required this.state,
    required this.l10n,
    required this.emptyHint,
    required this.onLoadMore,
  });

  final FollowListState state;
  final AppLocalizations l10n;
  final String emptyHint;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    // `_FeedList`'in (feed_screen.dart) AYNI gerekçeli deseni.
    if (state.results.isEmpty && state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.failure != null && state.results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(WfSpacing.lg),
          child: Text(socialFailureMessage(l10n, state.failure!)),
        ),
      );
    }
    if (state.results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(WfSpacing.lg),
          child: Text(emptyHint),
        ),
      );
    }

    final itemCount = state.results.length + (state.hasMore ? 1 : 0);
    return ListView.builder(
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (index >= state.results.length) {
          return Center(
            child: state.isLoadingMore
                ? const Padding(
                    padding: EdgeInsets.all(WfSpacing.md),
                    child: CircularProgressIndicator(),
                  )
                : TextButton(
                    onPressed: onLoadMore,
                    child: Text(l10n.discoveryLoadMore),
                  ),
          );
        }
        final user = state.results[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundImage: user.avatarUrl != null
                ? NetworkImage(user.avatarUrl!)
                : null,
            child: user.avatarUrl == null ? const Icon(Icons.person) : null,
          ),
          title: Text(user.displayName ?? user.username),
          // '@' bir sembol/ayraç, çeviri gerektirmiyor — `ProfileScreen`'in
          // AYNI '@${username}' deseninin kendisi (o dosyada çok satırlı
          // yazıldığından grep kontrolünden kaçıyor, bkz.
          // scripts/check_hardcoded_strings.sh'ın "tek satır" sınırlaması).
          subtitle: Text('@${user.username}'), // wf-ignore: hardcoded-text
          onTap: () => context.push('/profile/${user.userId}'),
        );
      },
    );
  }
}
