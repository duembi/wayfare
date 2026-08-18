import 'package:core/core.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// [TtsPort]'un `flutter_tts` implementasyonu.
///
/// `speak`/`setLanguage`/`stop` bu paketin `FlutterTts`'inin `Future<dynamic>`
/// (genelde `1`/`0` başarı kodu) döndüren metotlarını sarmalar — `TtsPort`
/// dosya başı doc'unun gerekçesiyle çağıran taraf bu kodlarla
/// ilgilenmiyor, sadece `Future<void>` olarak dışa veriliyor.
final class FlutterTtsAdapter implements TtsPort {
  /// [FlutterTtsAdapter] oluşturur. [flutterTts] testlerde sahte bir
  /// implementasyon geçirebilmek için isteğe bağlı — verilmezse gerçek
  /// `FlutterTts()` örneği kullanılır.
  FlutterTtsAdapter([FlutterTts? flutterTts])
    : _tts = flutterTts ?? FlutterTts();

  final FlutterTts _tts;

  @override
  Future<void> speak(String text) async {
    await _tts.speak(text);
  }

  @override
  Future<void> setLanguage(String languageCode) async {
    await _tts.setLanguage(languageCode);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}
