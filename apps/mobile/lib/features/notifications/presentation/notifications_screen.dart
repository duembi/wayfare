import 'dart:async';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:routes/features/notifications/application/notification_providers.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Bildirim kutusu ekranı (Faz 4, Sprint 4.5, ADR-0009). Push'tan
/// BAĞIMSIZ olarak da çalışır — `notifications` tablosu zaten
/// uygulama-içi bildirim kutusuna hizmet edecek şekilde tasarlandı (bkz.
/// ADR-0009 "Sonuçlar" bölümü).
final class NotificationsScreen extends ConsumerWidget {
  /// [NotificationsScreen] oluşturur.
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final notificationsAsync = ref.watch(notificationsListProvider);
    final controller = ref.read(notificationsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.notificationsTitle)),
      body: notificationsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text(l10n.notificationsEmptyHint)),
        data: (notifications) {
          if (notifications.isEmpty) {
            return Center(child: Text(l10n.notificationsEmptyHint));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(WfSpacing.md),
            itemCount: notifications.length,
            separatorBuilder: (context, index) =>
                const SizedBox(height: WfSpacing.sm),
            itemBuilder: (context, index) {
              final notification = notifications[index];
              return WfCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    notification.type == AppNotificationType.newFollower
                        ? Icons.person_add_outlined
                        : Icons.mode_comment_outlined,
                  ),
                  title: Text(_text(l10n, notification)),
                  trailing: notification.isRead
                      ? null
                      : const Icon(Icons.circle, size: WfSpacing.sm),
                  onTap: () {
                    if (!notification.isRead) {
                      unawaited(controller.markAsRead(notification.id));
                    }
                    _navigate(context, notification);
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _text(AppLocalizations l10n, AppNotification notification) {
    final who = notification.actorUsername ?? l10n.notificationsUnknownActor;
    return switch (notification.type) {
      AppNotificationType.newFollower => l10n.notificationsNewFollower(who),
      AppNotificationType.newComment => l10n.notificationsNewComment(who),
    };
  }

  void _navigate(BuildContext context, AppNotification notification) {
    switch (notification.type) {
      case AppNotificationType.newFollower:
        final actorId = notification.actorId;
        if (actorId != null) unawaited(context.push('/profile/$actorId'));
      case AppNotificationType.newComment:
        final routeId = notification.routeId;
        if (routeId != null) unawaited(context.push('/route/$routeId'));
    }
  }
}
