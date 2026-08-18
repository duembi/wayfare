import 'package:core/core.dart';
import 'package:test/test.dart';

double _variance(List<double> values) {
  final mean = values.reduce((a, b) => a + b) / values.length;
  final sumSq = values
      .map((v) => (v - mean) * (v - mean))
      .reduce((a, b) => a + b);
  return sumSq / values.length;
}

void main() {
  group('HeadingSmoother', () {
    test('yeni oluşturulduğunda value null', () {
      final smoother = HeadingSmoother();
      expect(smoother.value, isNull);
    });

    test('tek okuma sonrası yumuşatılmış değer okumanın kendisi', () {
      final smoother = HeadingSmoother();
      final result = smoother.add(90);
      expect(result, closeTo(90, 0.001));
      expect(smoother.value, closeTo(90, 0.001));
    });

    test(
      'reset sonrası iç durum sıfırlanır, ilk okuma yine doğrudan yansır',
      () {
        final smoother = HeadingSmoother()
          ..add(90)
          ..add(95)
          ..reset();

        expect(smoother.value, isNull);
        expect(smoother.add(10), closeTo(10, 0.001));
      },
    );

    test(
      '90 derece civarında gürültülü ama kararlı dizide titreşim belirgin '
      'azalır',
      () {
        final smoother = HeadingSmoother(alpha: 0.3);
        // Gerçek yön sabit ~90°, ±8° civarı gürültü.
        const noisy = [
          90.0,
          98.0,
          82.0,
          94.0,
          86.0,
          91.0,
          89.0,
          97.0,
          83.0,
          90.0,
        ];
        final smoothed = <double>[for (final r in noisy) smoother.add(r)];

        // Yumuşatılmış son değer gerçek ortalamaya (90) yakın kalmalı.
        expect(smoothed.last, closeTo(90, 3));

        // Asıl iddia: yumuşatılmış dizinin varyansı, ham dizinin
        // varyansından belirgin ölçüde (en az yarı yarıya) düşük olmalı —
        // yani filtre gerçekten titreşimi bastırıyor, sadece son değeri
        // değil tüm diziyi düzleştiriyor.
        final rawVariance = _variance(noisy);
        final smoothedVariance = _variance(smoothed);
        expect(smoothedVariance, lessThan(rawVariance / 2));
      },
    );

    group('0/360 sınırı (dairesel ortalama)', () {
      test(
        '359/1 civarında salınan gürültülü okumalar 0 civarında kararlı '
        'kalır, NAİF LİNEER ORTALAMANIN vereceği ~180 değerine SAPMAZ',
        () {
          final smoother = HeadingSmoother(alpha: 0.3);
          const noisy = [
            359.0,
            1.0,
            358.0,
            2.0,
            0.0,
            359.0,
            1.0,
            357.0,
            3.0,
            0.0,
          ];
          double last = 0;
          for (final reading in noisy) {
            last = smoother.add(reading);
          }

          // 0 civarındaki bir değeri [-180, 180) aralığına çevirip 0'a
          // yakınlığını kontrol et — sonuç 0/360 sınırının HER İKİ
          // tarafından da (ör. 359.5 veya 0.5) gelebilir, ikisi de doğru.
          final wrapped = last > 180 ? last - 360 : last;
          expect(wrapped, closeTo(0, 5));

          // Kritik regresyon kontrolü: sonuç kesinlikle 180 civarında
          // OLMAMALI — naif `(359 + 1) / 2` tarzı lineer ortalamanın
          // dizide birikerek üreteceği yanlış sonuç budur.
          expect(last, isNot(inInclusiveRange(150, 210)));
        },
      );

      test(
        "359'dan 1'e TEK adımlık geçiş 358° değil 2° derecelik fark "
        'olarak ele alınır',
        () {
          final smoother = HeadingSmoother(alpha: 0.5)..add(359);
          final result = smoother.add(1);

          // Lineer ortalama (359+1)/2 = 180 olurdu; doğru dairesel EMA
          // 0/360 sınırına yakın bir değer vermeli, 180'e değil.
          final wrapped = result > 180 ? result - 360 : result;
          expect(wrapped, closeTo(0, 3));
          expect(result, isNot(inInclusiveRange(150, 210)));
        },
      );

      test(
        '0 etrafında ileri geri sıçrayan (359 <-> 1) tek okumalar dahi '
        "180'e SIÇRAMAZ",
        () {
          final smoother = HeadingSmoother(alpha: 0.4)..add(0);
          final afterOne = smoother.add(359);
          final afterTwo = smoother.add(1);

          for (final v in [afterOne, afterTwo]) {
            final wrapped = v > 180 ? v - 360 : v;
            expect(wrapped.abs(), lessThan(10));
          }
        },
      );
    });

    test(
      'ani gerçek yön değişimi (0° -> 90° dönüş) aşırı gecikme olmadan '
      'izlenir',
      () {
        // alpha varsayılan (0.35) kullanılıyor — bkz. HeadingSmoother
        // doc'undaki gerekçe.
        final smoother = HeadingSmoother();
        // Önce 0 civarında kararlı hale gelsin.
        for (var i = 0; i < 10; i++) {
          smoother.add(0);
        }
        expect(smoother.value, closeTo(0, 0.5));

        // Kullanıcı aniden döner, yeni gerçek yön sabit 90°.
        final samples = <double>[for (var i = 0; i < 15; i++) smoother.add(90)];

        // Birkaç örnek içinde (fazla gecikme olmadan) hedefe belirgin
        // ölçüde yaklaşmalı — 5. örnekte (index 4) yarı yoldan fazlasını
        // katetmiş olmalı.
        expect(samples[4], greaterThan(45));
        // 8. örnekte (index 7) hedefin 10° içinde olmalı.
        expect(samples[7], closeTo(90, 10));
        // Yeterince örnekten sonra neredeyse tam yakınsamalı.
        expect(samples.last, closeTo(90, 1));
      },
    );
  });
}
