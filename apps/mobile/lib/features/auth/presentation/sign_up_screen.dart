import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:routes/features/auth/application/auth_providers.dart';
import 'package:routes/features/auth/presentation/auth_failure_l10n.dart';
import 'package:routes/l10n/app_localizations.dart';

/// E-posta/şifre ile yeni hesap açma ekranı. Başarılı kayıttan sonraki
/// yönlendirme go_router'ın redirect guard'ında yapılır — bkz.
/// `sign_in_screen.dart`'taki `SignInScreen` üzerindeki not.
final class SignUpScreen extends ConsumerStatefulWidget {
  /// [SignUpScreen] oluşturur.
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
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
        .signUp(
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
      appBar: AppBar(title: Text(l10n.authSignUpTitle)),
      body: Padding(
        padding: const EdgeInsets.all(WfSpacing.md),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.newUsername],
              decoration: InputDecoration(labelText: l10n.authEmailLabel),
            ),
            const SizedBox(height: WfSpacing.sm),
            TextField(
              controller: _passwordController,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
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
              label: l10n.authSignUpButton,
              onPressed: isLoading ? null : _submit,
            ),
            const SizedBox(height: WfSpacing.sm),
            WfButton.text(
              label: l10n.authSignUpHaveAccount,
              onPressed: isLoading ? null : () => context.pop(),
            ),
          ],
        ),
      ),
    );
  }
}
