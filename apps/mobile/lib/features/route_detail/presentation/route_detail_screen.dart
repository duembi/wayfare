import 'dart:async';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/discovery/presentation/routes_failure_l10n.dart';
import 'package:routes/features/route_detail/application/route_detail_providers.dart';
import 'package:routes/features/route_detail/application/route_detail_state.dart';
import 'package:routes/features/route_detail/presentation/social_failure_l10n.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Rota detay ekranı (Sprint 2.2) — tam metrikler, yıldızlama (optimistic
/// UI), yorumlar, rapor/engelle. Sprint 2.1'in `docs/backlog.md`'de
/// dokümante ettiği basitleştirme burada da geçerli: harita önizlemesi
/// YOK, sadece metin/metrik/sosyal alanlar.
final class RouteDetailScreen extends ConsumerWidget {
  /// [routeId] için bir detay ekranı oluşturur.
  const RouteDetailScreen({required this.routeId, super.key});

  /// Gösterilecek rotanın kimliği.
  final String routeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(routeDetailControllerProvider(routeId));
    final controller = ref.read(
      routeDetailControllerProvider(routeId).notifier,
    );
    final myUserId = ref.read(authPortProvider).currentUser?.id;

    ref.listen(routeDetailControllerProvider(routeId), (previous, next) {
      final failure = next.socialFailure;
      if (failure != null && failure != previous?.socialFailure) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(socialFailureMessage(l10n, failure))),
        );
      }
      // Faz 4, Sprint 4.3 — fotoğraf ekleme/silme hatası, AYNI desen.
      final mediaFailure = next.mediaFailure;
      if (mediaFailure != null && mediaFailure != previous?.mediaFailure) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(routesFailureMessage(l10n, mediaFailure))),
        );
      }
      // Yayınlama hatası — SADECE `detail` zaten yüklüyken anlamlı (ilk
      // yükleme hatası ayrı bir tam-ekran durumda gösteriliyor, aşağıda).
      final detailFailure = next.detailFailure;
      if (detailFailure != null &&
          detailFailure != previous?.detailFailure &&
          next.detail != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(routesFailureMessage(l10n, detailFailure))),
        );
      }
    });

    final detail = state.detail;

    return Scaffold(
      appBar: AppBar(
        title: Text(detail?.title ?? ''),
        actions: [
          if (detail != null && detail.creatorId != myUserId)
            PopupMenuButton<_MenuAction>(
              onSelected: (action) => switch (action) {
                _MenuAction.report => _showReportDialog(
                  context,
                  l10n,
                  controller,
                  targetType: ReportTargetType.route,
                  targetId: detail.id,
                ),
                _MenuAction.block => _confirmBlock(
                  context,
                  l10n,
                  controller,
                  detail.creatorId,
                ),
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _MenuAction.report,
                  child: Text(l10n.routeDetailMenuReport),
                ),
                PopupMenuItem(
                  value: _MenuAction.block,
                  child: Text(l10n.routeDetailMenuBlock),
                ),
              ],
            ),
          // Sprint 4.3'ün asıl kabul kriteri — bkz. `RoutesPort.
          // deleteRoute`'un doc'u. SADECE rota sahibi görür (RLS zaten
          // aynı kısıtı sunucu tarafında uyguluyor, bu SADECE giriş
          // noktasını gizliyor).
          if (detail != null && detail.creatorId == myUserId)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.routeDetailDeleteTooltip,
              onPressed: () =>
                  _confirmDelete(context, l10n, controller, detail.id),
            ),
        ],
      ),
      body: state.isLoadingDetail && detail == null
          ? const Center(child: CircularProgressIndicator())
          : state.detailFailure != null && detail == null
          ? Center(
              child: Text(routesFailureMessage(l10n, state.detailFailure!)),
            )
          : _DetailBody(
              detail: detail!,
              state: state,
              controller: controller,
              myUserId: myUserId,
              l10n: l10n,
            ),
    );
  }

  void _showReportDialog(
    BuildContext context,
    AppLocalizations l10n,
    RouteDetailController controller, {
    required ReportTargetType targetType,
    required String targetId,
  }) {
    final reasonController = TextEditingController();
    unawaited(
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.routeDetailReportDialogTitle),
          content: TextField(
            controller: reasonController,
            decoration: InputDecoration(
              hintText: l10n.routeDetailReportReasonHint,
            ),
            maxLines: 3,
          ),
          actions: [
            WfButton.text(
              label: l10n.commonCancel,
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            WfButton.primary(
              label: l10n.routeDetailReportSubmit,
              onPressed: () async {
                final reason = reasonController.text.trim();
                if (reason.isEmpty) return;
                Navigator.of(dialogContext).pop();
                final result = await controller.reportContent(
                  targetType: targetType,
                  targetId: targetId,
                  reason: reason,
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      result.isOk
                          ? l10n.routeDetailReportSent
                          : socialFailureMessage(l10n, result.failureOrNull!),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _confirmBlock(
    BuildContext context,
    AppLocalizations l10n,
    RouteDetailController controller,
    String creatorId,
  ) {
    unawaited(
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.routeDetailBlockConfirmTitle),
          content: Text(l10n.routeDetailBlockConfirmBody),
          actions: [
            WfButton.text(
              label: l10n.commonCancel,
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            WfButton.primary(
              label: l10n.routeDetailBlockConfirmButton,
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                final result = await controller.blockCreator(creatorId);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      result.isOk
                          ? l10n.routeDetailBlockedSnackbar
                          : socialFailureMessage(l10n, result.failureOrNull!),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(
    BuildContext context,
    AppLocalizations l10n,
    RouteDetailController controller,
    String routeId,
  ) {
    unawaited(
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.routeDetailDeleteConfirmTitle),
          content: Text(l10n.routeDetailDeleteConfirmBody),
          actions: [
            WfButton.text(
              label: l10n.commonCancel,
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            WfButton.primary(
              label: l10n.routeDetailDeleteConfirmButton,
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                final result = await controller.deleteRoute();
                if (!context.mounted) return;
                if (result.isOk) {
                  // Rota artık yok — geriye (profil/keşif listesine) dön.
                  context.pop();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        routesFailureMessage(l10n, result.failureOrNull!),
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

enum _MenuAction { report, block }

final class _DetailBody extends StatefulWidget {
  const _DetailBody({
    required this.detail,
    required this.state,
    required this.controller,
    required this.myUserId,
    required this.l10n,
  });

  final RouteDetail detail;
  final RouteDetailState state;
  final RouteDetailController controller;
  final String? myUserId;
  final AppLocalizations l10n;

  @override
  State<_DetailBody> createState() => _DetailBodyState();
}

final class _DetailBodyState extends State<_DetailBody> {
  final _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  /// Faz 4, Sprint 4.3 — `ProfileScreen._pickAndUploadAvatar`'ın (avatar
  /// yükleme) AYNI deseni: `file_picker`'ın yerleşik `FileType.image`'ı
  /// ile bir resim seçtirip `RouteDetailController.uploadPhoto`'ya
  /// yükletir.
  Future<void> _pickAndUploadPhoto(
    BuildContext context,
    RouteDetailController controller,
  ) async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return;
    if (!context.mounted) return;

    final bytes = await file.readAsBytes();
    final extension = p
        .extension(file.name)
        .replaceFirst('.', '')
        .toLowerCase();

    await controller.uploadPhoto(
      bytes: bytes,
      fileExtension: extension.isEmpty ? 'jpg' : extension,
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final state = widget.state;
    final l10n = widget.l10n;

    return ListView(
      padding: const EdgeInsets.all(WfSpacing.md),
      children: [
        if (detail.creatorUsername != null)
          InkWell(
            onTap: () => context.push('/profile/${detail.creatorId}'),
            child: Text(
              '@${detail.creatorUsername}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        const SizedBox(height: WfSpacing.sm),
        // Faz 4, Sprint 4.3 — rota fotoğrafları. `isOwner` SADECE rota
        // sahibiyken ekleme/silme kontrollerini gösterir (RLS zaten
        // sunucu tarafında aynı kısıtı uyguluyor, bu sadece UI'ı gizliyor).
        _PhotoGallery(
          state: state,
          isOwner: widget.myUserId == detail.creatorId,
          l10n: l10n,
          onAddPhoto: () => _pickAndUploadPhoto(context, widget.controller),
          onDeletePhoto: widget.controller.deletePhoto,
        ),
        const SizedBox(height: WfSpacing.sm),
        // `docs/01_MIMARI_VE_TEKNOLOJI.md`'nin "Yayınlamak açık bir eylem
        // olmalı" kuralı — SADECE rota sahibi, SADECE hâlâ `draft`iken
        // görür (RLS `routes_update_own` zaten aynı kısıtı sunucu
        // tarafında da uyguluyor, bu sadece UI'ı gizliyor — `_PhotoGallery`
        // `isOwner`'ın AYNI deseni).
        if (widget.myUserId == detail.creatorId &&
            detail.status == RouteStatus.draft) ...[
          WfButton.primary(
            label: l10n.routeDetailPublishButton,
            onPressed: state.isPublishing
                ? null
                : () => widget.controller.publish(),
          ),
          const SizedBox(height: WfSpacing.sm),
        ],
        Wrap(
          spacing: WfSpacing.lg,
          runSpacing: WfSpacing.sm,
          children: [
            WfStatChip(
              label: l10n.routeEditorDistanceLabel,
              value: formatDistance(detail.lengthM),
            ),
            if (detail.estDurationS != null)
              WfStatChip(
                label: l10n.routeEditorDurationLabel,
                value: formatDuration(detail.estDurationS!.toDouble()),
              ),
            if (detail.elevationGainM != null)
              WfStatChip(
                label: l10n.routeEditorElevationLabel,
                value: '${detail.elevationGainM!.round()} m',
              ),
          ],
        ),
        if (detail.description != null) ...[
          const SizedBox(height: WfSpacing.md),
          Text(detail.description!),
        ],
        const SizedBox(height: WfSpacing.md),
        Row(
          children: [
            IconButton(
              onPressed: state.isTogglingStar
                  ? null
                  : widget.controller.toggleStar,
              tooltip: state.isStarred
                  ? l10n.routeDetailUnstarTooltip
                  : l10n.routeDetailStarTooltip,
              icon: Icon(state.isStarred ? Icons.star : Icons.star_border),
            ),
            Text('${detail.starCount}'),
          ],
        ),
        const Divider(height: WfSpacing.xl),
        Text(
          l10n.routeDetailCommentsTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: WfSpacing.sm),
        if (state.isLoadingComments)
          const Center(child: CircularProgressIndicator())
        else if (state.comments.isEmpty)
          Text(l10n.routeDetailNoComments)
        else
          for (final comment in state.comments)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(comment.authorUsername ?? ''),
              subtitle: Text(comment.body),
              trailing: comment.authorId == widget.myUserId
                  ? IconButton(
                      tooltip: l10n.routeDetailDeleteCommentTooltip,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () =>
                          widget.controller.deleteComment(comment.id),
                    )
                  : null,
            ),
        const SizedBox(height: WfSpacing.sm),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _commentController,
                decoration: InputDecoration(
                  hintText: l10n.routeDetailCommentHint,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.send),
              // [Sprint 2.4 — erişilebilirlik geçişi] eksikti, gerçek
              // grep taramasıyla yakalandı: uygulamadaki TEK tooltip'siz
              // IconButton buydu (docs/01_MIMARI_VE_TEKNOLOJI.md Prensip 6
              // "her ikon butonuna Semantics(label:...)" — tooltip zaten
              // Flutter'da otomatik semantic label sağlıyor, ayrı bir
              // Semantics sarmalayıcı gerekmiyor).
              tooltip: l10n.routeDetailSendCommentTooltip,
              onPressed: state.isSubmittingComment
                  ? null
                  : () {
                      final body = _commentController.text.trim();
                      if (body.isEmpty) return;
                      unawaited(widget.controller.submitComment(body));
                      _commentController.clear();
                    },
            ),
          ],
        ),
      ],
    );
  }
}

/// Rota fotoğrafları galerisi (Faz 4, Sprint 4.3) — bilerek BASİT: yatay
/// kaydırma yeterli, karşılaştırma gerektiren bir carousel kütüphanesi
/// EKLENMEDİ (sprint planının kendi kısıtı). `isOwner` iken sona bir
/// "ekle" karesi eklenir; her fotoğrafın üstünde (SADECE `isOwner` iken)
/// bir silme rozeti var — `ProfileScreen`'in avatar kamera rozetinin AYNI
/// deseni (Material varsayılan 48dp dokunma hedefi KORUNUYOR, bkz. o
/// dosyanın kendi gerekçeli notu).
final class _PhotoGallery extends StatelessWidget {
  const _PhotoGallery({
    required this.state,
    required this.isOwner,
    required this.l10n,
    required this.onAddPhoto,
    required this.onDeletePhoto,
  });

  final RouteDetailState state;
  final bool isOwner;
  final AppLocalizations l10n;
  final VoidCallback onAddPhoto;
  final ValueChanged<String> onDeletePhoto;

  static const _tileSize = 96.0;

  @override
  Widget build(BuildContext context) {
    if (state.media.isEmpty && !isOwner) {
      // Başkasının hiç fotoğrafı yoksa boş bir galeri satırı göstermenin
      // anlamı yok — kendi rotasında ise "ekle" karesi hâlâ görünmeli.
      return const SizedBox.shrink();
    }
    return SizedBox(
      height: _tileSize,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: state.media.length + (isOwner ? 1 : 0),
        separatorBuilder: (context, index) =>
            const SizedBox(width: WfSpacing.sm),
        itemBuilder: (context, index) {
          if (index >= state.media.length) {
            return _AddPhotoTile(
              isUploading: state.isUploadingMedia,
              tooltip: l10n.routeDetailAddPhotoTooltip,
              onPressed: onAddPhoto,
            );
          }
          final photo = state.media[index];
          return Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: WfRadius.mdBorder,
                child: Image.network(
                  photo.url,
                  width: _tileSize,
                  height: _tileSize,
                  fit: BoxFit.cover,
                ),
              ),
              if (isOwner)
                Positioned(
                  right: -16,
                  top: -16,
                  child: Material(
                    color: Theme.of(context).colorScheme.error,
                    shape: const CircleBorder(),
                    child: IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      color: Theme.of(context).colorScheme.onError,
                      tooltip: l10n.routeDetailDeletePhotoTooltip,
                      onPressed: () => onDeletePhoto(photo.id),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

final class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({
    required this.isUploading,
    required this.tooltip,
    required this.onPressed,
  });

  final bool isUploading;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _PhotoGallery._tileSize,
      height: _PhotoGallery._tileSize,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outline),
          borderRadius: WfRadius.mdBorder,
        ),
        child: Center(
          child: isUploading
              ? const CircularProgressIndicator()
              : IconButton(
                  icon: const Icon(Icons.add_a_photo),
                  tooltip: tooltip,
                  onPressed: onPressed,
                ),
        ),
      ),
    );
  }
}
