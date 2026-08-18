/// Arka plan konum takibinin örnekleme ayarları (Faz 3).
///
/// Doküman ("Arka plan konum" bölümü) sabit yüksek hızlı örneklemenin pil
/// katili olduğunu vurguluyor. Zamana dayalı bir aralık yerine METRE bazlı
/// [distanceFilter] tercih edildi — `geolocator`'ın kendi dokümantasyonunun
/// önerdiği daha pil-dostu yaklaşım budur: kullanıcı hareketsizken (örn. bir
/// yerde otururken) hiç güncelleme gelmez, zaman bazlı bir `intervalDuration`
/// ise hareketsizken bile periyodik olarak GPS'i uyandırmaya devam eder.
///
/// Tam aktivite-bazlı adaptif örnekleme (1 Hz boşta / 20 Hz yürürken / 50 Hz
/// navigasyonda) bilinçli olarak KAPSAM DIŞI bırakıldı — bu, ayrı bir
/// aktivite tanıma özelliği gerektirir. Bunun yerine çağıranın kendi
/// [distanceFilter] değerini geçebilmesi, gelecekte böyle bir katmanın bu
/// config'i sarmalayarak adaptif hale getirmesine izin verir.
final class BackgroundLocationConfig {
  /// [BackgroundLocationConfig] oluşturur.
  ///
  /// Varsayılan [distanceFilter] (15 m) bilinçli olarak muhafazakar: sık
  /// GPS uyanması yerine anlamlı hareket eşiği bekler. Bildirim metinleri
  /// varsayılan Türkçe kopyayı taşır — üretimde `l10n` ile
  /// override edilmesi beklenir (bkz. görev raporu, bu alan şimdilik hiçbir
  /// ekrandan tüketilmiyor).
  const BackgroundLocationConfig({
    this.distanceFilter = 15,
    this.notificationTitle = 'Rota takip ediliyor',
    this.notificationText = 'Konumun arka planda güncelleniyor.',
    this.notificationChannelName = 'Arka Plan Konum',
  });

  /// Yeni bir konum güncellemesi tetiklemek için metre cinsinden minimum
  /// hareket mesafesi. `geolocator`'ın `LocationSettings.distanceFilter`
  /// alanına doğrudan maplenir.
  final int distanceFilter;

  /// Android'de foreground service'in kalıcı bildirim başlığı. Android 14+
  /// `FOREGROUND_SERVICE_LOCATION` gereksinimi bu bildirimi zorunlu kılıyor
  /// (bkz. docs/01_MIMARI_VE_TEKNOLOJI.md). iOS'ta hiçbir etkisi yok — iOS'un
  /// "foreground service" kavramı yok, arka plan `UIBackgroundModes` ile
  /// sağlanıyor.
  final String notificationTitle;

  /// Android foreground service bildiriminin gövde metni.
  final String notificationText;

  /// Android bildirim kanalının kullanıcıya görünen adı (sistem
  /// ayarlarında listelenir).
  final String notificationChannelName;
}
