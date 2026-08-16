import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

// `infra/supabase` altında yerel bir Supabase çalışıyor olmalı
// (`supabase start`) — bu testler gerçek HTTP çağrıları yapar, mock değil.
// ANON_KEY yerel dev sabiti (her yerel Supabase projesinde aynı, sır değil).
const _url = 'http://127.0.0.1:54321';
const _anonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.'
    'CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0';

void main() {
  late SupabaseClient client;
  late SupabaseAuthAdapter adapter;

  setUp(() {
    // PKCE (varsayılan flow) kod doğrulayıcısını kalıcı depoya yazar; bu
    // testlerde gerçek bir Flutter uygulaması (Supabase.initialize) yok, o
    // yüzden implicit flow'a düşüyoruz. E-posta/şifre akışları için fark
    // etmez — PKCE asıl OAuth (Google/Apple) akışında önemli, gerçek
    // uygulama main.dart'ta Supabase.initialize() ile kalıcı storage'ı
    // otomatik kuracak.
    client = SupabaseClient(
      _url,
      _anonKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );
    adapter = SupabaseAuthAdapter(client);
  });

  tearDown(() async {
    await client.dispose();
  });

  String uniqueEmail() =>
      'auth-test-${DateTime.now().microsecondsSinceEpoch}@example.com';

  group("SupabaseAuthAdapter — gerçek yerel Supabase'e karşı", () {
    test('signUpWithEmail: yeni kullanıcı için Ok<AuthUser>', () async {
      final result = await adapter.signUpWithEmail(
        email: uniqueEmail(),
        password: 'StrongPass123!',
      );
      expect(result.isOk, isTrue);
      expect(result.valueOrNull, isA<AuthUser>());
    });

    test('signUpWithEmail: zayıf şifre için Err<WeakPassword>', () async {
      final result = await adapter.signUpWithEmail(
        email: uniqueEmail(),
        password: '123',
      );

      expect(result.isErr, isTrue);
      expect(result.failureOrNull, isA<WeakPassword>());
    });

    test(
      'signUpWithEmail: kayıtlı e-posta için Err<EmailAlreadyInUse>',
      () async {
        final email = uniqueEmail();
        final first = await adapter.signUpWithEmail(
          email: email,
          password: 'StrongPass123!',
        );
        expect(first.isOk, isTrue);

        final second = await adapter.signUpWithEmail(
          email: email,
          password: 'AnotherStrongPass456!',
        );

        expect(second.isErr, isTrue);
        expect(second.failureOrNull, isA<EmailAlreadyInUse>());
      },
    );

    test(
      'signInWithEmail: yanlış şifre için Err<InvalidCredentials>',
      () async {
        final email = uniqueEmail();
        await adapter.signUpWithEmail(email: email, password: 'CorrectPass1!');

        final result = await adapter.signInWithEmail(
          email: email,
          password: 'WrongPass1!',
        );

        expect(result.isErr, isTrue);
        expect(result.failureOrNull, isA<InvalidCredentials>());
      },
    );

    test(
      'signInWithEmail: doğru bilgilerle Ok<AuthUser>, sonra signOut',
      () async {
        final email = uniqueEmail();
        const password = 'CorrectPass1!';
        await adapter.signUpWithEmail(email: email, password: password);

        final signIn = await adapter.signInWithEmail(
          email: email,
          password: password,
        );

        expect(signIn.isOk, isTrue);
        expect(signIn.valueOrNull?.email, email);
        expect(adapter.currentUser?.email, email);

        final signOut = await adapter.signOut();

        expect(signOut.isOk, isTrue);
        expect(adapter.currentUser, isNull);
      },
    );

    test(
      'signInWithGoogle/signInWithApple: OAuth henüz kurulmadı, Err<OAuthFailed>',
      () async {
        final google = await adapter.signInWithGoogle();
        final apple = await adapter.signInWithApple();

        expect(google.failureOrNull, isA<OAuthFailed>());
        expect(apple.failureOrNull, isA<OAuthFailed>());
      },
    );

    test(
      'refreshSession: gerçek girişten sonra oturumu sessizce yeniler '
      '(Sprint 1.1 kabul kriteri)',
      () async {
        final email = uniqueEmail();
        const password = 'CorrectPass1!';
        await adapter.signUpWithEmail(email: email, password: password);
        await adapter.signInWithEmail(email: email, password: password);

        final result = await adapter.refreshSession();

        expect(result.isOk, isTrue);
        expect(result.valueOrNull?.email, email);
      },
    );
  });

  group('SupabaseAuthAdapter — ağ hataları', () {
    test(
      'signInWithEmail: sunucuya ulaşılamıyorsa Err<NetworkUnavailable> '
      '(Sprint 1.1 kabul kriteri: "ağ yokken anlamlı hata")',
      () async {
        // 127.0.0.1:1 — hiçbir şeyin dinlemediği bir port, bağlantı
        // kesinlikle reddedilir. Gerçekten AuthRetryableFetchException
        // fırlattığı canlı doğrulandı (bkz. commit mesajı) — tahmin değil.
        final unreachableClient = SupabaseClient(
          'http://127.0.0.1:1',
          _anonKey,
          authOptions: const AuthClientOptions(
            authFlowType: AuthFlowType.implicit,
          ),
        );
        final unreachableAdapter = SupabaseAuthAdapter(unreachableClient);

        final result = await unreachableAdapter.signInWithEmail(
          email: uniqueEmail(),
          password: 'StrongPass123!',
        );

        expect(result.failureOrNull, isA<NetworkUnavailable>());

        await unreachableClient.dispose();
      },
    );
  });
}
