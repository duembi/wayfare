import 'package:meta/meta.dart';

/// Bir rotaya yapılmış yorum (Sprint 2.2). Yazar bilgisi (kullanıcı adı)
/// PostgREST'in `profiles` ile gömülü (embedded) join'inden geliyor —
/// ayrı bir sorgu gerekmiyor.
@immutable
final class RouteComment {
  /// [RouteComment] oluşturur.
  const RouteComment({
    required this.id,
    required this.routeId,
    required this.authorId,
    required this.authorUsername,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Yorum kimliği.
  final String id;

  /// Ait olduğu rota.
  final String routeId;

  /// Yazarın kullanıcı kimliği.
  final String authorId;

  /// Yazarın kullanıcı adı — silinmiş/eksik profil durumunda `null`
  /// olabilir (FK `on delete cascade` olduğu için pratikte nadir, ama
  /// PostgREST join'i teorik olarak boş dönebilir).
  final String? authorUsername;

  /// Yorum metni.
  final String body;

  /// Oluşturulma zamanı.
  final DateTime createdAt;

  /// Son düzenlenme zamanı — hiç düzenlenmediyse `createdAt`'le aynı.
  final DateTime updatedAt;
}
