/// Sesli yönlendirme (text-to-speech) için port (Faz 3 "Sesli yönlendirme
/// (TTS, çok dilli)" — bkz. `docs/backlog.md`). `flutter_tts` gibi bir
/// SDK'nın somut implementasyonu `packages/adapters`'da yaşar
/// (`FlutterTtsAdapter`).
///
/// `MapPort`'la aynı gerekçeyle metotlar `Future<Result<T, F>>` DEĞİL, düz
/// `Future<void>`: bir konuşma isteğinin başarısız olması (ör. cihazda dil
/// paketi yok, TTS motoru meşgul) çağıran için anlamlı bir şekilde
/// eyleme geçirilebilir değil — navigasyonu durdurmaz, sadece o tek
/// talimat sesli okunmamış olur. Çağıran taraf (`NavigationController`)
/// bu yüzden hataları yutar, navigasyon durum makinesini ETKİLEMEZ.
abstract interface class TtsPort {
  /// Verilen [text]'i, [setLanguage] ile en son ayarlanan dilde seslendirir.
  Future<void> speak(String text);

  /// TTS motorunun dilini ayarlar (ör. `'tr-TR'`, `'en-US'`).
  Future<void> setLanguage(String languageCode);

  /// Sürmekte olan bir konuşmayı durdurur (ör. navigasyon iptal edildiğinde).
  Future<void> stop();
}
