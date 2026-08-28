import 'package:core/domain/report_status.dart';
import 'package:core/domain/report_target_type.dart';
import 'package:meta/meta.dart';

/// Moderasyon kuyruğundaki tek bir rapor (Faz 4, Sprint 4.4) — `reports`
/// tablosunun (bkz. `0014_moderation.sql`) domain karşılığı. Bilinçli
/// olarak BASİT: hedefin (rota/yorum/kullanıcı) başlığı/kullanıcı adı
/// gibi bir JOIN'e dayanan bağlam GÖSTERMİYOR — sprint planının kendi
/// kısıtı ("basit bir moderatör listesi ekranı").
@immutable
final class ModeratorReport {
  /// [ModeratorReport] oluşturur.
  const ModeratorReport({
    required this.id,
    required this.reporterUsername,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.status,
    required this.isOverdue,
    required this.createdAt,
  });

  /// Rapor kimliği.
  final String id;

  /// Raporu açan kullanıcının adı — otomatik tarama tarafından üretilen
  /// SİSTEM raporlarında `null` (bkz. `reports.reporter_id` NULL olabilir,
  /// `0014_moderation.sql`'in "basit otomatik tarama" bölümü).
  final String? reporterUsername;

  /// Raporlanan içerik türü.
  final ReportTargetType targetType;

  /// Raporlanan içeriğin kimliği (rota/yorum/kullanıcı, `targetType`'a göre).
  final String targetId;

  /// Rapor gerekçesi.
  final String reason;

  /// Moderasyon durumu.
  final ReportStatus status;

  /// 24 saatlik SLA süresi dolmuş mu (bkz. `mark_overdue_reports()`).
  final bool isOverdue;

  /// Oluşturulma zamanı.
  final DateTime createdAt;
}
