import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  const a = LatLng(latitude: 40.98, longitude: 29.02);
  const b = LatLng(latitude: 41.04, longitude: 29);
  const c = LatLng(latitude: 41.1, longitude: 29.1);

  List<LatLng> locations(List<Waypoint> waypoints) => [
    for (final w in waypoints) w.location,
  ];

  group('writeGpx + parseGpx round-trip', () {
    test('birden fazla nokta — konumlar korunur', () {
      final waypoints = [
        const Waypoint(id: '1', location: a),
        const Waypoint(id: '2', location: b),
        const Waypoint(id: '3', location: c),
      ];

      final xmlContent = writeGpx(name: 'Test Rotası', waypoints: waypoints);
      final parsed = parseGpx(xmlContent);

      expect(locations(parsed), locations(waypoints));
    });

    test('tek noktalı rota (uç durum)', () {
      final waypoints = [const Waypoint(id: '1', location: a)];

      final xmlContent = writeGpx(name: 'Tek Nokta', waypoints: waypoints);
      final parsed = parseGpx(xmlContent);

      expect(parsed, hasLength(1));
      expect(parsed.single.location, a);
    });

    test('boş waypoint listesi — boş <rte> üretir ve boş liste geri döner', () {
      final xmlContent = writeGpx(name: 'Boş', waypoints: const []);
      final parsed = parseGpx(xmlContent);

      expect(parsed, isEmpty);
    });

    test('yazılan XML geçerli GPX 1.1 <rte> şeklinde', () {
      final xmlContent = writeGpx(
        name: 'Rota',
        waypoints: [const Waypoint(id: '1', location: a)],
      );

      expect(xmlContent, contains('version="1.1"'));
      expect(xmlContent, contains('<rte>'));
      expect(xmlContent, contains('<rtept'));
      expect(xmlContent, contains('lat="40.98"'));
      expect(xmlContent, contains('lon="29.02"'));
    });

    test('her ayrıştırılan waypoint benzersiz bir id alır', () {
      final waypoints = [
        const Waypoint(id: '1', location: a),
        const Waypoint(id: '2', location: b),
      ];
      final parsed = parseGpx(writeGpx(name: 'x', waypoints: waypoints));

      expect(parsed[0].id, isNot(parsed[1].id));
    });
  });

  group('parseGpx — gerçek şekilli <trk> dosyaları', () {
    test('<trk>/<trkseg>/<trkpt> ayrıştırılır', () {
      const xmlContent = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="Strava" xmlns="http://www.topografix.com/GPX/1/1">
  <trk>
    <name>Morning Run</name>
    <trkseg>
      <trkpt lat="40.98" lon="29.02"><ele>12.3</ele></trkpt>
      <trkpt lat="41.04" lon="29.0"><ele>15.1</ele></trkpt>
    </trkseg>
  </trk>
</gpx>
''';

      final parsed = parseGpx(xmlContent);

      expect(parsed, hasLength(2));
      expect(
        parsed[0].location,
        const LatLng(latitude: 40.98, longitude: 29.02),
      );
      expect(parsed[1].location, const LatLng(latitude: 41.04, longitude: 29));
    });

    test('birden fazla <trkseg> birleştirilir', () {
      const xmlContent = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1"><trk>
  <trkseg><trkpt lat="1" lon="1"/></trkseg>
  <trkseg><trkpt lat="2" lon="2"/></trkseg>
</trk></gpx>
''';

      final parsed = parseGpx(xmlContent);

      expect(parsed, hasLength(2));
    });

    test('boş <trk> (trkseg/trkpt yok) — boş liste, exception yok', () {
      const xmlContent = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1"><trk><name>Boş İz</name></trk></gpx>
''';

      expect(parseGpx(xmlContent), isEmpty);
    });
  });

  group('parseGpx — gerçek şekilli <rte> dosyaları', () {
    test('<rte>/<rtept> ayrıştırılır, <ele> yoksayılır', () {
      const xmlContent = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="Komoot" xmlns="http://www.topografix.com/GPX/1/1">
  <rte>
    <name>Planned Hike</name>
    <rtept lat="40.98" lon="29.02"/>
    <rtept lat="41.04" lon="29.0"/>
    <rtept lat="41.1" lon="29.1"/>
  </rte>
</gpx>
''';

      final parsed = parseGpx(xmlContent);

      expect(parsed, hasLength(3));
      expect(parsed[2].location, const LatLng(latitude: 41.1, longitude: 29.1));
    });

    test('boş <rte> (hiç rtept yok) — boş liste, exception yok', () {
      const xmlContent = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1"><rte><name>Boş Rota</name></rte></gpx>
''';

      expect(parseGpx(xmlContent), isEmpty);
    });

    test('hem <rte> hem <trk> varsa <rte> önceliklidir', () {
      const xmlContent = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1">
  <rte><rtept lat="9" lon="9"/></rte>
  <trk><trkseg><trkpt lat="1" lon="1"/><trkpt lat="2" lon="2"/></trkseg></trk>
</gpx>
''';

      final parsed = parseGpx(xmlContent);

      expect(parsed, hasLength(1));
      expect(parsed.single.location, const LatLng(latitude: 9, longitude: 9));
    });
  });

  group('parseGpx — hatalı girdi', () {
    test('bozuk XML GpxParseException fırlatır (ham XML exception değil)', () {
      expect(
        () => parseGpx('<gpx><rte><rtept lat="1" lon="1"></gpx>'),
        throwsA(isA<GpxParseException>()),
      );
    });

    test('tamamen alakasız metin GpxParseException fırlatır', () {
      expect(
        () => parseGpx('bu bir GPX dosyası değil'),
        throwsA(isA<GpxParseException>()),
      );
    });

    test('kök <gpx> etiketi yoksa GpxParseException fırlatır', () {
      expect(
        () => parseGpx('<?xml version="1.0"?><notgpx></notgpx>'),
        throwsA(isA<GpxParseException>()),
      );
    });

    test('ne <rte> ne <trk> varsa GpxParseException fırlatır', () {
      expect(
        () => parseGpx('<gpx version="1.1"></gpx>'),
        throwsA(isA<GpxParseException>()),
      );
    });

    test('rtept lat özniteliği eksikse GpxParseException fırlatır', () {
      const xmlContent =
          '<gpx version="1.1"><rte><rtept lon="29"/></rte></gpx>';

      expect(() => parseGpx(xmlContent), throwsA(isA<GpxParseException>()));
    });

    test('trkpt lon sayısal değilse GpxParseException fırlatır', () {
      const xmlContent = '''
<gpx version="1.1"><trk><trkseg>
  <trkpt lat="41" lon="not-a-number"/>
</trkseg></trk></gpx>
''';

      expect(() => parseGpx(xmlContent), throwsA(isA<GpxParseException>()));
    });

    test('GpxParseException mesajı boş değil', () {
      try {
        parseGpx('not xml at all <<<');
        fail('exception bekleniyordu');
      } on GpxParseException catch (e) {
        expect(e.message, isNotEmpty);
        expect(e.toString(), contains('GpxParseException'));
      }
    });
  });

  group('writeGpxTrack', () {
    test('yazılan XML geçerli GPX 1.1 <trk>/<trkseg>/<trkpt> şeklinde', () {
      final points = [
        TrackPoint(location: a, timestamp: DateTime.utc(2026, 8, 19, 10)),
        TrackPoint(
          location: b,
          timestamp: DateTime.utc(2026, 8, 19, 10, 0, 5),
        ),
      ];

      final xmlContent = writeGpxTrack(name: 'Sabah Yürüyüşü', points: points);

      expect(xmlContent, contains('version="1.1"'));
      expect(xmlContent, contains('<trk>'));
      expect(xmlContent, contains('<trkseg>'));
      expect(xmlContent, contains('<trkpt'));
      expect(xmlContent, contains('lat="40.98"'));
      expect(xmlContent, contains('lon="29.02"'));
      expect(xmlContent, contains('<name>Sabah Yürüyüşü</name>'));
      // ISO 8601 UTC, saniye çözünürlüğü doğrulanabilir kısım.
      expect(xmlContent, contains('<time>2026-08-19T10:00:00'));
      expect(xmlContent, contains('<time>2026-08-19T10:00:05'));
    });

    test("yerel saat dilimi UTC'ye çevrilerek yazılır", () {
      final local = DateTime(2026, 8, 19, 15, 30).toLocal();
      final points = [TrackPoint(location: a, timestamp: local)];

      final xmlContent = writeGpxTrack(name: 'x', points: points);

      expect(xmlContent, contains('<time>${local.toUtc().toIso8601String()}'));
    });

    test('boş nokta listesi — boş <trkseg> üretir, exception yok', () {
      final xmlContent = writeGpxTrack(name: 'Boş İz', points: const []);

      expect(xmlContent, contains('<trk>'));
      expect(xmlContent, contains('<trkseg'));
      expect(xmlContent, isNot(contains('<trkpt')));
    });

    test(
      'parseGpx round-trip — koordinatlar korunur (zaman damgası '
      'parseGpx tarafından okunmuyor, bu beklenen)',
      () {
        final points = [
          TrackPoint(location: a, timestamp: DateTime.now()),
          TrackPoint(location: b, timestamp: DateTime.now()),
          TrackPoint(location: c, timestamp: DateTime.now()),
        ];

        final xmlContent = writeGpxTrack(name: 'İz', points: points);
        final parsed = parseGpx(xmlContent);

        expect(
          locations(parsed),
          [for (final p in points) p.location],
        );
      },
    );
  });
}
