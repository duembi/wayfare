/// Ağ bağlantı durumu için port (Sprint 1.4) — `packages/adapters`'daki
/// somut implementasyon (bugün `connectivity_plus`) bunun arkasında
/// değişebilir.
abstract interface class ConnectivityPort {
  /// Şu anda bir bağlantı var mı (yalnızca arayüz durumu — gerçek internet
  /// erişimini garanti etmez, ör. bir Wi-Fi ağına bağlı ama internetsiz
  /// olunabilir; outbox senkronizasyonu bunu bir istek başarısızlığıyla
  /// zaten ele alır).
  Future<bool> isConnected();

  /// Bağlantı durumu değiştikçe yayınlanır.
  Stream<bool> onConnectivityChanged();
}
