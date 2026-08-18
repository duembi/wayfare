import 'package:meta/meta.dart';

/// Bir [Maneuver]'ın türü — Valhalla'nın `maneuvers[].type` tamsayı kodunun
/// sadeleştirilmiş karşılığı.
///
/// KASITLI OLARAK Valhalla'nın ~40 kadar tip kodunun tamamını kapsamıyor:
/// yaya/bisiklet/scooter navigasyonunda kullanıcıya gösterilecek ikon/sesli
/// talimat için gerçekten ayrım gerektiren, yaygın olan tipler açıkça
/// eşleniyor (bkz. [maneuverTypeFromValhalla]). Eşlenmeyen her kod
/// [continue_]'a düşer — talimat metni ([Maneuver.instruction]) zaten
/// Valhalla'dan geldiği için bu düşüşte bilgi kaybı görece küçüktür (ör.
/// "sokak adı değişti", "rampaya devam et" gibi ince ayrımlar tek bir
/// jenerik tipe toplanır).
enum ManeuverType {
  /// Düz devam (yol/sokak değişikliği olmadan).
  straight,

  /// Rotanın başlangıç noktası.
  start,

  /// Rotanın varış noktası.
  destination,

  /// Hafif sola dönüş.
  slightLeft,

  /// Sola dönüş.
  left,

  /// Sert sola dönüş.
  sharpLeft,

  /// Hafif sağa dönüş.
  slightRight,

  /// Sağa dönüş.
  right,

  /// Sert sağa dönüş.
  sharpRight,

  /// U dönüşü (sağa veya sola).
  uTurn,

  /// Bir ada kavşağa (roundabout) giriş.
  roundaboutEnter,

  /// Bir ada kavşaktan çıkış.
  roundaboutExit,

  /// Yukarıdakilerin hiçbirine uymayan veya ayrım gerektirmeyen her şey
  /// (ör. rampa, şerit değişikliği, sokak adı değişikliği, feribot/transit
  /// adımları) — jenerik "yolunuza devam edin". `continue` bir Dart anahtar
  /// kelimesi olduğu için sondaki alt çizgi zorunlu.
  continue_,
}

/// Valhalla'nın `maneuvers[].type` tamsayı kodunu [ManeuverType]'a eşler.
///
/// Kodlar Valhalla'nın herkese açık `odin/proto/directions.proto`
/// (`DirectionsLeg_Maneuver_Type`) tanımından alındı. **Bu ortamda çalışan
/// gerçek bir Valhalla instance'ı olmadığından (bkz. Ç? notu/adapter test
/// dosyası) canlı bir `/route` yanıtıyla doğrulanamadı** — dokümante edilen
/// koda karşı elle yazıldı, `valhalla_routing_adapter_test.dart`'taki
/// fixture testi bu eşlemeyi hedefliyor.
ManeuverType maneuverTypeFromValhalla(int code) => switch (code) {
  1 || 2 || 3 => ManeuverType.start, // kStart / kStartRight / kStartLeft
  4 ||
  5 ||
  6 => ManeuverType.destination, // kDestination / kDestinationRight/Left
  8 => ManeuverType.straight, // kContinue
  9 => ManeuverType.slightRight, // kSlightRight
  10 => ManeuverType.right, // kRight
  11 => ManeuverType.sharpRight, // kSharpRight
  12 || 13 => ManeuverType.uTurn, // kUturnRight / kUturnLeft
  14 => ManeuverType.sharpLeft, // kSharpLeft
  15 => ManeuverType.left, // kLeft
  16 => ManeuverType.slightLeft, // kSlightLeft
  26 => ManeuverType.roundaboutEnter, // kRoundaboutEnter
  27 => ManeuverType.roundaboutExit, // kRoundaboutExit
  _ => ManeuverType.continue_,
};

/// Bir `RouteSegment`'in tek bir dönüş-dönüş (turn-by-turn) talimatı —
/// Valhalla `/route` yanıtının `legs[].maneuvers[]` dizisindeki tek bir
/// elemanın domain karşılığı.
@immutable
final class Maneuver {
  /// [Maneuver] oluşturur.
  const Maneuver({
    required this.instruction,
    required this.type,
    required this.distanceM,
    required this.durationS,
    this.streetName,
  });

  /// Kullanıcıya gösterilecek/okunacak ham talimat metni (Valhalla'dan,
  /// İngilizce gelir — sunum katmanı gerekirse yerelleştirir/yeniden
  /// yazar).
  final String instruction;

  /// Manevra türü (ikon/sesli talimat seçimi için).
  final ManeuverType type;

  /// Bu manevrayı takip eden bacağın mesafesi, metre (Valhalla `length` km
  /// döner, burada metreye çevrilmiş halde tutulur).
  final double distanceM;

  /// Tahmini süre, saniye.
  final double durationS;

  /// Manevranın üzerinde olduğu sokak/yol adı — Valhalla `street_names`
  /// dizisi boşsa (isimsiz patika/yol) `null`.
  final String? streetName;
}
