import 'package:core/domain/domain.dart';

/// Füzyonlanmış pusula yönü için port (Faz 3). `flutter_compass` gibi bir
/// SDK'nın somut implementasyonu `packages/adapters`'da yaşar — bkz.
/// `FlutterCompassHeadingAdapter`.
///
/// `LocationPort.positionStream()` ile aynı tek-stream desenini izler.
/// Kasıtlı olarak SABİT bir örnekleme hızı DAYATMIYORUZ: port, adapter'ın
/// verdiği hızda emit eder; docs/01_MIMARI_VE_TEKNOLOJI.md §5.3'teki
/// duruma-göre-örnekleme hattı (hareketsiz 1 Hz, yürüyüş 20 Hz, navigasyon
/// 50 Hz — ayrı bir Faz 3 işi, aktivite tanıma/arka plan konum çalışmasına
/// bağlı) bu stream'i ileride `Stream.transform`/throttle gibi
/// operatörlerle sarmalayarak ekleyebilir, port imzası KIRILMAZ.
//
// Tek metotlu olması kasıtlı: CLAUDE.md §5 Ports & Adapters deseni gereği
// vendor değişimi (flutter_compass → başka bir pusula SDK'sı gibi) tek bir
// sınıfı değiştirmekle sınırlı kalmalı — top-level fonksiyona indirgemek bu
// sınır çizgisini yok eder (bkz. aynı gerekçeyle RoutingPort).
// ignore: one_member_abstracts
abstract interface class HeadingPort {
  /// Sürekli pusula yönü güncellemeleri.
  Stream<Heading> headingStream();
}
