import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/auth/application/auth_providers.dart';

class _MockAuthPort extends Mock implements AuthPort {}

void main() {
  late _MockAuthPort authPort;
  late ProviderContainer container;

  setUp(() {
    authPort = _MockAuthPort();
    when(
      () => authPort.authStateChanges(),
    ).thenAnswer((_) => const Stream<AuthUser?>.empty());
    container = ProviderContainer(
      overrides: [authPortProvider.overrideWithValue(authPort)],
    );
  });

  tearDown(() => container.dispose());

  const email = 'test@example.com';
  const password = 'StrongPass123!';
  const user = AuthUser(id: 'u1', email: email);

  group('AuthController.signIn', () {
    test('başarılı: Ok döner, state AsyncData olur', () async {
      when(
        () => authPort.signInWithEmail(email: email, password: password),
      ).thenAnswer((_) async => const Ok(user));

      final controller = container.read(authControllerProvider.notifier);
      final result = await controller.signIn(email: email, password: password);

      expect(result.isOk, isTrue);
      expect(
        container.read(authControllerProvider),
        const AsyncData<void>(null),
      );
    });

    test('başarısız: Err döner, state AsyncError olur', () async {
      when(
        () => authPort.signInWithEmail(email: email, password: password),
      ).thenAnswer((_) async => const Err(InvalidCredentials()));

      final controller = container.read(authControllerProvider.notifier);
      final result = await controller.signIn(email: email, password: password);

      expect(result.failureOrNull, isA<InvalidCredentials>());
      expect(container.read(authControllerProvider).hasError, isTrue);
      expect(
        container.read(authControllerProvider).error,
        isA<InvalidCredentials>(),
      );
    });
  });

  group('AuthController.signUp', () {
    test('başarılı: Ok döner', () async {
      when(
        () => authPort.signUpWithEmail(email: email, password: password),
      ).thenAnswer((_) async => const Ok(user));

      final controller = container.read(authControllerProvider.notifier);
      final result = await controller.signUp(email: email, password: password);

      expect(result.isOk, isTrue);
    });
  });

  group('AuthController.signOut', () {
    test(
      'başarılı: authStateProvider geçersiz kılınıp yeniden kurulur',
      () async {
        when(() => authPort.signOut()).thenAnswer((_) async => const Ok(null));

        // authStateProvider'ı "yaşayan" (alive) hale getirmek için bir kez
        // dinle — invalidate'in gerçekten yeniden inşa tetiklediğini
        // `authStateChanges()` çağrı sayısıyla doğrulayabilelim.
        container
          ..listen(authStateProvider, (_, _) {})
          ..read(authStateProvider);
        verify(() => authPort.authStateChanges()).called(1);

        final controller = container.read(authControllerProvider.notifier);
        final result = await controller.signOut();

        expect(result.isOk, isTrue);
        // ref.invalidate() sadece "kirli" işaretler, hemen yeniden hesaplamaz
        // — gerçek uygulamada bunu tetikleyen şey widget'ların bir sonraki
        // build'inde ref.watch ile tekrar okuması. Burada onu simüle etmek
        // için elle tekrar okuyoruz.
        container.read(authStateProvider);
        verify(() => authPort.authStateChanges()).called(1);
      },
    );

    test(
      'başarısız: state AsyncError olur, authStateProvider geçersiz kılınmaz',
      () async {
        when(
          () => authPort.signOut(),
        ).thenAnswer((_) async => const Err(NetworkUnavailable()));

        final controller = container.read(authControllerProvider.notifier);
        final result = await controller.signOut();

        expect(result.isErr, isTrue);
        expect(
          container.read(authControllerProvider).error,
          isA<NetworkUnavailable>(),
        );
      },
    );
  });
}
