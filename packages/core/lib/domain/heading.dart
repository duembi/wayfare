import 'package:meta/meta.dart';

/// Füzyonlanmış pusula yönü — platformun kendi sensör füzyonunun (Android
/// `TYPE_ROTATION_VECTOR`, iOS `CLLocationManager`'ın füzyonlanmış pusula
/// servisi) çıktısı. Bkz. docs/01_MIMARI_VE_TEKNOLOJI.md §5.3: kendi
/// ivmeölçer+jiroskop+manyetometre füzyon filtremizi (Madgwick/complementary)
/// YAZMIYORUZ — bu tip her zaman platformun zaten füzyonladığı bir değeri
/// taşır.
///
/// **ÖNEMLİ — kuzey referansı platforma göre FARKLI olabilir.** Bu port'un
/// somut implementasyonu olan `FlutterCompassHeadingAdapter`
/// (packages/adapters) için doğrulandı:
/// * **Android**: `TYPE_ROTATION_VECTOR`'ın azimut'u MANYETİK kuzeye göredir
///   (coğrafi/gerçek kuzeye göre değil).
/// * **iOS**: `CLHeading.trueHeading` GERÇEK (coğrafi) kuzeye göredir —
///   CoreLocation konumdan manyetik sapmayı (declination) otomatik telafi
///   eder.
///
/// Harita döndürme (bearing) mantığı bu platform farkını hesaba katmadan
/// [degrees]'i doğrudan MapLibre kamera bearing'ine bağlarsa, Android'de
/// haritanın ufak bir sapmayla (manyetik declination kadar) yanlış
/// döneceğini unutma — bu, map-rotation UI işine (bu göreve dahil değil, Faz
/// 3'te ayrı bir iş) devredilen bir TODO.
@immutable
final class Heading {
  /// [Heading] oluşturur.
  const Heading({required this.degrees, this.accuracyDegrees});

  /// Yön, derece cinsinden, 0-360 aralığında, 0 kuzey (bkz. sınıf doc'u —
  /// HANGİ kuzey platforma bağlı).
  final double degrees;

  /// Sapma payı, derece cinsinden (± bu kadar derece hata olabilir) — yalnızca
  /// platform bu değeri güvenilir şekilde raporladığında dolu.
  ///
  /// `flutter_compass` API'sinde bu alan hem Android hem iOS'ta mevcut, ANCAK
  /// Android tarafında birkaç sabit kovaya (yüksek→15°, orta→30°,
  /// düşük→45°, bilinmiyor→-1) eşleniyor — gerçek hata bundan farklı
  /// olabilir (paketin kendi doc yorumu). iOS'ta `CLHeading.headingAccuracy`
  /// platform tarafından daha güvenilir hesaplanıyor. Adapter, negatif/bilinmeyen
  /// değerleri null'a çevirir — bkz. `FlutterCompassHeadingAdapter`.
  final double? accuracyDegrees;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Heading &&
        other.degrees == degrees &&
        other.accuracyDegrees == accuracyDegrees;
  }

  @override
  int get hashCode => Object.hash(degrees, accuracyDegrees);

  @override
  String toString() => 'Heading($degrees°, ±${accuracyDegrees ?? "?"}°)';
}
