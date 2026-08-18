import 'dart:math' as math;

/// Ham pusula okumalarındaki titreşimi/ani sıçramaları azaltan üstel
/// hareketli ortalama (EMA) filtresi.
///
/// Platform zaten füzyonlanmış bir heading veriyor olsa da (bkz. `Heading`
/// domain tipinin doc'u ve docs/01_MIMARI_VE_TEKNOLOJI.md §5.3), manyetik parazit ve anlık
/// sıçramalar hâlâ görülebilir — bu sınıf, o kalan titreşimi bir Madgwick/
/// complementary füzyon filtresi OLMADAN (bu bilerek yazılmıyor) azaltmak
/// için var.
///
/// Yön AÇISAL bir büyüklüktür (dairesel) — 359° ile 1° arasındaki fark 2°'dir,
/// 358° DEĞİL. Ham dereceler üzerinde doğrudan lineer ortalama
/// (`(359 + 1) / 2 = 180`) bu döngüsel sınırı YANLIŞ hesaplar — pusula tam
/// kuzeyi geçerken filtrenin anlık olarak güneyi göstermesi gibi klasik bir
/// hataya yol açar (bkz. heading_smoothing_test.dart, "0/360 sınırı" grubu).
///
/// Çözüm: her dereceyi birim çember üzerinde bir vektöre çevirip
/// (`(cos θ, sin θ)`) EMA'yı vektör bileşenleri üzerinde uygula, sonra
/// `atan2` ile dereceye geri dön. Vektör ortalaması döngüsel sınırı doğal
/// olarak doğru ele alır — 359° ve 1°'nin vektörleri birbirine yakındır,
/// ortalamaları da 0° civarında kalır.
class HeadingSmoother {
  /// [HeadingSmoother] oluşturur.
  ///
  /// [alpha], EMA'nın "yeni okumaya ne kadar ağırlık ver" katsayısı, `(0, 1]`
  /// aralığında. `1.0` filtre yok demektir (her okuma doğrudan yansır);
  /// `0`'a yaklaştıkça daha pürüzsüz ama daha gecikmeli olur.
  ///
  /// **Varsayılan 0.35'in gerekçesi:** örnek-sayısı cinsinden düşünüldüğünde
  /// (zaman değil — bkz. aşağıdaki not), bu değer ~3-4 örnekte gürültünün
  /// büyük kısmını bastırırken (heading_smoothing_test.dart'taki "gürültülü
  /// ama kararlı dizi" testi, varyansı ~26'dan ~1.2'ye düşürüyor) gerçek bir
  /// yön değişimini (ör. kullanıcı döner) ~10 örnek içinde %90'ın üzerinde
  /// yakalıyor (bkz. "ani gerçek yön değişimi" testi) — yani UI'da fark
  /// edilir bir gecikme yaratmıyor. 0.35, "birkaç titrek okumayı görmezden
  /// gel ama gerçek bir dönüşü sürüklenerek de olsa hızlı takip et" dengesini
  /// tutan orta bir değer; çok düşük (ör. 0.1) gerçek dönüşleri gözle
  /// görülür şekilde geciktirir, çok yüksek (ör. 0.7) titreşimi yeterince
  /// bastırmaz.
  ///
  /// **Not — örnekleme hızından bağımsız:** bu sabit ÖRNEK SAYISI cinsinden
  /// ayarlandı, saniye cinsinden değil. docs/01_MIMARI_VE_TEKNOLOJI.md
  /// §5.3'teki duruma-göre-değişken örnekleme hattı (1/20/50 Hz) devreye
  /// girdiğinde, aynı `alpha` daha yüksek Hz'de daha kısa bir zaman sabitine
  /// (daha az gecikme) karşılık gelecek — bu, "navigasyon aktifken daha hızlı
  /// tepki" isteğiyle aslında UYUMLU bir yön kayması, ama gelecekteki o iş
  /// bunu ölçüp gerekirse hıza göre `alpha`'yı ayarlayabilir; port/adapter
  /// API'sinde bir kırılma gerekmez.
  HeadingSmoother({this.alpha = 0.35})
    : assert(alpha > 0 && alpha <= 1, 'alpha (0, 1] aralığında olmalı');

  /// EMA ağırlık katsayısı.
  final double alpha;

  double? _x;
  double? _y;

  /// Şu ana kadarki en son yumuşatılmış yön, derece (0-360 aralığında,
  /// dairesel normalize edilmiş). Henüz hiç [add] çağrılmadıysa null.
  double? get value {
    final x = _x;
    final y = _y;
    if (x == null || y == null) return null;
    return _normalizeDegrees(_toDegrees(math.atan2(y, x)));
  }

  /// Yeni bir ham okuma ekler, iç durumu günceller ve yumuşatılmış değeri
  /// döner.
  double add(double rawDegrees) {
    final rad = _toRadians(rawDegrees);
    final sampleX = math.cos(rad);
    final sampleY = math.sin(rad);

    final prevX = _x;
    final prevY = _y;
    if (prevX == null || prevY == null) {
      _x = sampleX;
      _y = sampleY;
    } else {
      _x = prevX + alpha * (sampleX - prevX);
      _y = prevY + alpha * (sampleY - prevY);
    }

    return value!;
  }

  /// İç durumu sıfırlar (ör. yeni bir navigasyon oturumu başlarken, eski
  /// oturumdan kalan yönün yeni okumaları geciktirmesini önlemek için).
  void reset() {
    _x = null;
    _y = null;
  }

  double _toRadians(double degrees) => degrees * math.pi / 180;

  double _toDegrees(double radians) => radians * 180 / math.pi;

  double _normalizeDegrees(double degrees) {
    final mod = degrees % 360;
    return mod < 0 ? mod + 360 : mod;
  }
}
