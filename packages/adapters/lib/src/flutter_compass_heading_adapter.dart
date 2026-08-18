import 'package:core/core.dart';
import 'package:flutter_compass/flutter_compass.dart';

/// [HeadingPort]'un `flutter_compass` implementasyonu.
///
/// ## Neden `sensors_plus` DEĞİL, `flutter_compass`
/// Görev tanımında ilk aday `sensors_plus`'tı (adapters pubspec'inde başka
/// bir sensör paketi zaten yok). pub.dev'den doğrulandı (sürüm 7.1.0,
/// 2026-08): bu paket yalnızca BEŞ HAM sensör stream'i veriyor
/// (`accelerometerEvents`, `userAccelerometerEvents`, `gyroscopeEvents`,
/// `magnetometerEvents`, `barometerEvents`) — füzyonlanmış bir yön/attitude
/// çıktısı YOK. Bunları kendimiz birleştirmek docs/01_MIMARI_VE_TEKNOLOJI.md
/// §5.3'ün açıkça yasakladığı şey ("Kendi Madgwick filtreni yazma — platformun
/// füzyonlanmış çıktısını kullan"). Bu yüzden `flutter_compass`'a (0.8.1,
/// pub.dev'den doğrulandı — 191 beğeni, 73.7k haftalık indirme, doğrulanmış
/// yayıncı, min Dart SDK 2.12 bu projenin ^3.12.2'siyle sorunsuz) geçildi.
///
/// **Platform kaynak kodu incelenerek doğrulandı (varsayılmadı):**
/// * Android — `FlutterCompassPlugin.java`: birincil olarak
///   `Sensor.TYPE_ROTATION_VECTOR` (Android'in füzyonlanmış sensörü)
///   kullanıyor, `SensorManager.getRotationMatrixFromVector()` ile azimuta
///   çeviriyor. Bu sensörü desteklemeyen (eski/nadir) cihazlarda ham
///   ivmeölçer+manyetometreye düşüyor (kod içindeki log mesajı: "Rotation
///   vector sensor not supported on device, falling back to accelerometer
///   and magnetic field") — bu bir CİHAZ YETENEĞİ fallback'i, paketin genel
///   tasarımı füzyonlanmış çıktı vermek.
/// * iOS — `SwiftFlutterCompassPlugin.swift`: `CLLocationManager`'ın
///   `didUpdateHeading` callback'i, `CLHeading.trueHeading` — CoreLocation'ın
///   kendi füzyonlanmış pusula servisi (yalnızca `headingAccuracy > 0`
///   olduğunda event yayınlanıyor, yani geçersiz okumalar zaten filtreli
///   geliyor).
///
/// **Kuzey referansı platforma göre FARKLI — bkz. [Heading.degrees] doc'u.**
/// Android manyetik kuzey raporlar, iOS gerçek (coğrafi) kuzey raporlar; bu
/// paket ikisini normalize etmiyor. Harita döndürme mantığı bu farkı hesaba
/// katmalı — bu, map-rotation UI işine (bu görevin KAPSAMI DIŞINDA, canlı
/// cihazda pusula ile doğrulanması gereken ayrı bir Faz 3 işi) devredilen
/// bir not.
final class FlutterCompassHeadingAdapter implements HeadingPort {
  /// [FlutterCompassHeadingAdapter] oluşturur.
  const FlutterCompassHeadingAdapter();

  @override
  Stream<Heading> headingStream() {
    final events = FlutterCompass.events;
    if (events == null) {
      // Web gibi desteklenmeyen platformlarda `FlutterCompass.events` null
      // döner (paketin kendi doc'u) — boş stream, hata fırlatmak yerine.
      return const Stream.empty();
    }

    return events.where((event) => event.heading != null).map((event) {
      final rawAccuracy = event.accuracy;
      // Android tarafında bilinmeyen doğruluk -1 olarak kodlanıyor (bkz. bu
      // dosyanın sınıf doc'u) — negatif/sıfır-altı değerleri "bilinmiyor"
      // (null) olarak ele al, [Heading.accuracyDegrees]'in "yalnızca
      // güvenilir raporlandığında dolu" sözleşmesini korumak için.
      final accuracyDegrees = (rawAccuracy == null || rawAccuracy < 0)
          ? null
          : rawAccuracy;

      return Heading(degrees: event.heading!, accuracyDegrees: accuracyDegrees);
    });
  }
}
