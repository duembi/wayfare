import 'package:meta/meta.dart';

/// Bir navigasyon oturumu bittiğinde (`NavArrived`'a taşınan) "sadece
/// tamamlanma istatistikleri" — Sprint 2.1'in `RouteSummary`'siyle
/// KARIŞTIRILMAMALI.
///
/// `RouteSummary` keşif/discovery listesindeki bir satırın karşılığıdır:
/// `id`, `title`, `categories`, `starCount`, `commentCount`,
/// `previewGeoJson`, `createdAt` gibi tamamen farklı bir amaca (bir rotayı
/// listede TANITMAK) hizmet eden alanlar taşır. Navigasyon bitişinde
/// gösterilecek "X km, Y dakikada tamamladın" özeti bunların hiçbirine
/// ihtiyaç duymaz — `RouteSummary`'yi burada kullanmak, sahte/boş
/// değerlerle doldurulması gereken bir sürü gereksiz alan anlamına
/// gelirdi. Bu yüzden `RoutePlan`'ın zaten taşıdığı toplamlarla birebir
/// aynı şekilde, sadece daha hafif bir tip tanımlandı.
@immutable
final class NavCompletionSummary {
  /// [NavCompletionSummary] oluşturur.
  const NavCompletionSummary({
    required this.distanceM,
    required this.durationS,
    this.elevationGainM,
  });

  /// Tamamlanan rotanın toplam mesafesi, metre (plandaki, GERÇEKTE
  /// kaydedilen değil — gerçek zamanlı iz/kayıt Faz 3'ün sonraki bir
  /// sprint'inin işi, bkz. görev raporu "sonraki sprint" notu).
  final double distanceM;

  /// Planlanan toplam süre, saniye.
  final double durationS;

  /// Toplam tırmanış, metre — veri yoksa `null` (`RoutePlan.elevationGainM`
  /// ile aynı "veri yok" / "düz rota" ayrımı).
  final double? elevationGainM;
}
