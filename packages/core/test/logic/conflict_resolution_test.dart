import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  final older = DateTime(2026);
  final newer = DateTime(2026, 1, 2);

  group('kendi taslağı istisnası', () {
    test('yerel taslak sunucudan ESKİ olsa bile yerel kazanır', () {
      final winner = resolveConflict(
        localUpdatedAt: older,
        serverUpdatedAt: newer,
        isOwnActiveDraft: true,
      );
      expect(winner, ConflictWinner.local);
    });

    test(
      'yerel taslak sunucudan YENİ ise de yerel kazanır (beklendiği gibi)',
      () {
        final winner = resolveConflict(
          localUpdatedAt: newer,
          serverUpdatedAt: older,
          isOwnActiveDraft: true,
        );
        expect(winner, ConflictWinner.local);
      },
    );
  });

  group('sunucu otoritedir (genel durum)', () {
    test('sunucu yerelden yeniyse sunucu kazanır', () {
      final winner = resolveConflict(
        localUpdatedAt: older,
        serverUpdatedAt: newer,
        isOwnActiveDraft: false,
      );
      expect(winner, ConflictWinner.server);
    });

    test('yerel sunucudan yeniyse yerel kazanır', () {
      final winner = resolveConflict(
        localUpdatedAt: newer,
        serverUpdatedAt: older,
        isOwnActiveDraft: false,
      );
      expect(winner, ConflictWinner.local);
    });

    test('eşit zaman damgasında yerel kazanır (gereksiz yazma yapılmaz)', () {
      final winner = resolveConflict(
        localUpdatedAt: older,
        serverUpdatedAt: older,
        isOwnActiveDraft: false,
      );
      expect(winner, ConflictWinner.local);
    });
  });
}
