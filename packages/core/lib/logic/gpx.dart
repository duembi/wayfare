import 'package:core/domain/lat_lng.dart';
import 'package:core/domain/track_point.dart';
import 'package:core/domain/waypoint.dart';
import 'package:xml/xml.dart';

/// GPX içeriği ayrıştırılamadığında [parseGpx] tarafından fırlatılır.
///
/// Hem yapısal olarak bozuk XML'i (kapanmamış etiket vb. — `xml` paketinin
/// kendi `XmlParserException`/`XmlTagException` tiplerini) HEM DE
/// sözdizimsel olarak geçerli ama GPX semantiği taşımayan girdiyi (ne
/// `<rte>` ne `<trk>` var, veya bir noktada `lat`/`lon` eksik/sayısal
/// değil) tek bir tip altında toplar — çağıran taraf (ör.
/// `route_editor_screen.dart`) `xml` paketinin iç exception hiyerarşisini
/// bilmek zorunda kalmadan tek bir `on GpxParseException` ile hem
/// kullanıcıya SnackBar mesajı gösterebilir hem de loglayabilir.
final class GpxParseException implements Exception {
  /// [message] açıklamasıyla bir [GpxParseException] oluşturur.
  const GpxParseException(this.message);

  /// Hatanın kullanıcıya/loglara gösterilebilecek açıklaması.
  final String message;

  @override
  String toString() => 'GpxParseException: $message';
}

/// Wayfare'in GPX çıktısında `creator` özniteliğine yazılan uygulama adı.
const String _gpxCreator = 'Wayfare';

/// [waypoints] listesini, [name] başlığıyla, GPX 1.1 XML metnine
/// dönüştürür.
///
/// TASARIM KARARI — `<rte>/<rtept>` (rota), `<trk>/<trkseg>/<trkpt>`
/// (iz/track) DEĞİL: GPX şeması ikisi arasında sıkı bir ayrım
/// zorunlu kılmıyor ama yaygın kabul gören yorum şu — `<trk>` bir GPS
/// alıcısının GERÇEKTEN kaydettiği bir hareketi temsil eder (zaman
/// damgalı, "nerede/ne zaman geçildiği" önemlidir); `<rte>` ise
/// kullanıcının ÖNCEDEN planladığı, takip edilmesi istenen bir nokta
/// dizisidir. Wayfare'in rota editörü haritada elle dokunularak/
/// sürüklenerek çizilir — hiçbir zaman bir GPS alıcısından kaydedilmiş
/// bir hareket değildir — bu yüzden semantik olarak `<rte>` daha doğru
/// bir eşleşme (RideWithGPS/Komoot gibi araçlar da "planlanmış rota"
/// dışa aktarımında aynı şekli kullanır). [parseGpx] yine de İTHALAT
/// için her iki şekli de kabul ediyor (bkz. o fonksiyonun doc'u) —
/// Strava/Komoot/AllTrails gibi üçüncü taraf uygulamalardan
/// (docs/backlog.md'deki gelecek entegrasyon, bu görevin kapsamı DIŞINDA)
/// gelen dosyalar `<trk>` kullanabilir.
///
/// [Waypoint.id] GPX'e YAZILMAZ — GPX'in böyle bir kavramı yok, ve bu
/// kimlik zaten sadece uygulama-içi Command pattern'in (undo/redo)
/// çalışması için var, dışa aktarılan dosyanın anlamıyla ilgisiz.
/// Yükseklik (`<ele>`) de yazılmıyor — [Waypoint] hiç yükseklik
/// taşımıyor (bkz. domain/waypoint.dart), uydurma bir değer yazmaktansa
/// hiç yazmamak tercih edildi.
String writeGpx({required String name, required List<Waypoint> waypoints}) {
  final builder = XmlBuilder()
    ..processing('xml', 'version="1.0" encoding="UTF-8"');
  builder.element(
    'gpx',
    attributes: {
      'version': '1.1',
      'creator': _gpxCreator,
      'xmlns': 'http://www.topografix.com/GPX/1/1',
    },
    nest: () {
      builder.element(
        'rte',
        nest: () {
          builder.element('name', nest: name);
          for (final waypoint in waypoints) {
            builder.element(
              'rtept',
              attributes: {
                'lat': waypoint.location.latitude.toString(),
                'lon': waypoint.location.longitude.toString(),
              },
            );
          }
        },
      );
    },
  );
  return builder.buildDocument().toXmlString(pretty: true);
}

/// [points] listesini, [name] başlığıyla, GPX 1.1 `<trk>/<trkseg>/<trkpt>`
/// XML metnine dönüştürür — kaydedilmiş bir GPS izinin (Faz 3 "iz kaydı")
/// dışa aktarımı.
///
/// [writeGpx]'ten AYRI bir fonksiyon (aynı adı "repurpose" etmek yerine):
/// semantik GERÇEKTEN farklı. [writeGpx] `<rte>` yazar (ÖNCEDEN planlanmış,
/// zaman damgasız bir nokta dizisi, bkz. o fonksiyonun dosya başı doc'u);
/// bu fonksiyon `<trk>` yazar (GPS alıcısının GERÇEKTEN kaydettiği bir
/// hareket, her noktada GPX 1.1 şemasının zorunlu kıldığı ISO 8601 UTC
/// `<time>` damgasıyla). `NavigationController`'ın topladığı [TrackPoint]
/// listesi zaten bu zaman bilgisini taşıdığından ([Waypoint] taşımaz), iki
/// fonksiyonu birleştirmek ya `Waypoint`'e anlamsız bir opsiyonel
/// `timestamp` alanı eklemeyi ya da `writeGpx`'in imzasını
/// bozmayı gerektirirdi — ikisi de gerekçesiz karmaşıklık.
///
/// [TrackPoint.timestamp] her zaman UTC'ye çevrilip (`toUtc()`) yazılır —
/// GPX 1.1 şeması `<time>` için yerel saat dilimini DEĞİL, UTC'yi
/// zorunlu kılar.
String writeGpxTrack({required String name, required List<TrackPoint> points}) {
  final builder = XmlBuilder()
    ..processing('xml', 'version="1.0" encoding="UTF-8"');
  builder.element(
    'gpx',
    attributes: {
      'version': '1.1',
      'creator': _gpxCreator,
      'xmlns': 'http://www.topografix.com/GPX/1/1',
    },
    nest: () {
      builder.element(
        'trk',
        nest: () {
          builder
            ..element('name', nest: name)
            ..element(
              'trkseg',
              nest: () {
                for (final point in points) {
                  builder.element(
                    'trkpt',
                    attributes: {
                      'lat': point.location.latitude.toString(),
                      'lon': point.location.longitude.toString(),
                    },
                    nest: () {
                      builder.element(
                        'time',
                        nest: point.timestamp.toUtc().toIso8601String(),
                      );
                    },
                  );
                }
              },
            );
        },
      );
    },
  );
  return builder.buildDocument().toXmlString(pretty: true);
}

/// GPX XML'ini bir [Waypoint] listesine dönüştürür.
///
/// Hem Wayfare'in kendi yazdığı `<rte>/<rtept>` şeklini HEM DE GPS-kaydı/
/// track dışa aktarımlarında yaygın olan `<trk>/<trkseg>/<trkpt>` şeklini
/// kabul eder (bkz. [writeGpx] doc'undaki tasarım gerekçesi) — üçüncü
/// taraf uygulamalardan gelen dosyalar hangisini kullanırsa kullansın içe
/// aktarma çalışır. Dosyada HEM `<rte>` HEM `<trk>` varsa `<rte>`
/// önceliklidir (Wayfare'in kendi biçimi).
///
/// GPX'in `id` kavramı olmadığından her noktaya YENİ bir uygulama-içi
/// kimlik üretilir (bkz. [Waypoint.id] doc'u — kararlı olması yeter,
/// GPX'teki sırayla eşleşmesi gerekmez). `<ele>` (yükseklik) varsa
/// sessizce yok sayılır — [Waypoint] hiç yükseklik taşımıyor.
///
/// Girdi ayrıştırılamıyorsa (bozuk XML) veya GPX semantiği taşımıyorsa
/// (ne `<rte>` ne `<trk>` var, veya bir noktada `lat`/`lon` eksik/sayısal
/// değil) [GpxParseException] fırlatır — `xml` paketinin ham exception'ı
/// asla çağırana sızmaz.
List<Waypoint> parseGpx(String xmlContent) {
  final XmlDocument document;
  try {
    document = XmlDocument.parse(xmlContent);
  } catch (e) {
    throw GpxParseException('GPX XML çözümlenemedi: $e');
  }

  if (document.findAllElements('gpx').isEmpty) {
    throw const GpxParseException(
      'Kök <gpx> etiketi bulunamadı — geçerli bir GPX dosyası değil.',
    );
  }

  final routeElements = document.findAllElements('rte');
  if (routeElements.isNotEmpty) {
    return _pointsFrom(
      routeElements.expand((rte) => rte.findElements('rtept')),
      tagName: 'rtept',
    );
  }

  final trackElements = document.findAllElements('trk');
  if (trackElements.isNotEmpty) {
    final points = trackElements
        .expand((trk) => trk.findElements('trkseg'))
        .expand((seg) => seg.findElements('trkpt'));
    return _pointsFrom(points, tagName: 'trkpt');
  }

  throw const GpxParseException(
    'GPX dosyasında ne <rte> ne <trk> bulundu — içe aktarılacak nokta yok.',
  );
}

/// [points] (`<rtept>` veya `<trkpt>` elemanları) içindeki `lat`/`lon`
/// özniteliklerinden [Waypoint] listesi üretir. [tagName] sadece hata
/// mesajının hangi etiketten bahsettiğini netleştirmek için.
List<Waypoint> _pointsFrom(
  Iterable<XmlElement> points, {
  required String tagName,
}) {
  // Aynı milisaniyede birden fazla parseGpx çağrısı olsa bile TEK bir
  // çağrı içindeki noktalar birbirinden bu sayaçla ayrışıyor; farklı
  // çağrılar arasında çakışma da pratikte önemsiz — bu kimlikler sadece
  // "az önce içe aktarılan taslağın" Command pattern'i için var, sunucuya
  // hiç gitmiyor (bkz. Waypoint.id doc'u).
  final callTimestamp = DateTime.now().microsecondsSinceEpoch;
  final result = <Waypoint>[];
  var index = 0;
  for (final point in points) {
    final latAttr = point.getAttribute('lat');
    final lonAttr = point.getAttribute('lon');
    if (latAttr == null || lonAttr == null) {
      throw GpxParseException('<$tagName> için lat/lon özniteliği eksik.');
    }
    final lat = double.tryParse(latAttr);
    final lon = double.tryParse(lonAttr);
    if (lat == null || lon == null) {
      throw GpxParseException(
        '<$tagName> içindeki lat/lon sayısal değil ("$latAttr", "$lonAttr").',
      );
    }
    result.add(
      Waypoint(
        id: 'gpx-$callTimestamp-$index',
        location: LatLng(latitude: lat, longitude: lon),
      ),
    );
    index++;
  }
  return result;
}
