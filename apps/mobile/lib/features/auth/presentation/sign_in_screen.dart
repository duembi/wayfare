import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:routes/features/auth/application/auth_providers.dart';
import 'package:routes/features/auth/presentation/auth_failure_l10n.dart';
import 'package:routes/l10n/app_localizations.dart';

/// E-posta/şifre ile giriş ekranı. Başarılı girişten sonra yönlendirme
/// burada değil, go_router'ın redirect guard'ında yapılır (bkz.
/// `app/router.dart`) — bu ekran sadece giriş denemesinden sorumlu.
final class SignInScreen extends ConsumerStatefulWidget {
  /// [SignInScreen] oluşturur.
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    await ref
        .read(authControllerProvider.notifier)
        .signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.authSignInTitle)),
      body: Padding(
        padding: const EdgeInsets.all(WfSpacing.md),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: InputDecoration(labelText: l10n.authEmailLabel),
            ),
            const SizedBox(height: WfSpacing.sm),
            TextField(
              controller: _passwordController,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(labelText: l10n.authPasswordLabel),
            ),
            if (authState.hasError) ...[
              const SizedBox(height: WfSpacing.sm),
              Text(
                authFailureMessage(l10n, authState.error! as AuthFailure),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: WfSpacing.md),
            WfButton.primary(
              label: l10n.authSignInButton,
              onPressed: isLoading ? null : _submit,
            ),
            const SizedBox(height: WfSpacing.sm),
            WfButton.text(
              label: l10n.authSignInNoAccount,
              onPressed: isLoading ? null : () => context.push('/sign-up'),
            ),
          ],
        ),
      ),
    );
  }
}
