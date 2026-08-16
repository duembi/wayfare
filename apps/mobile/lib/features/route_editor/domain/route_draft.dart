import 'package:core/core.dart';
import 'package:meta/meta.dart';

/// Diskten geri yüklenen bir rota taslağı — editör açılışında
/// `RouteDraftRepository.loadDraft`'ın döndürdüğü, uygulama kapanıp
/// açılsa bile hayatta kalan durum (Sprint 1.3 kabul kriteri).
@immutable
final class RouteDraft {
  /// [RouteDraft] oluşturur.
  const RouteDraft({
    required this.id,
    required this.title,
    required this.mode,
    required this.waypoints,
  });

  /// Taslağın kararlı, cihaz içi kimliği.
  final String id;

  /// Kullanıcının henüz girmemiş olabileceği başlık.
  final String? title;

  /// Ulaşım modu.
  final TravelMode mode;

  /// Sırasıyla waypoint'ler.
  final List<Waypoint> waypoints;
}
