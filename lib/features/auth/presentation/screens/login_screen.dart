import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/config/app_env.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/presentation/submit_mixin.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../auth_di.dart';
import '../../domain/validation/auth_validators.dart';

/// Email + password sign-in for an existing account.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SubmitStateMixin<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final email = _email.text.trim();
    final ok = await submit(
      () => ref
          .read(authRepositoryProvider)
          .signInWithEmail(email: email, password: _password.text),
    );
    if (ok) TextInput.finishAutofillContext();
    if (!ok && mounted) {
      final failure = submitFailure;
      if (failure is AuthFailure &&
          failure.reason == AuthFailureReason.emailNotVerified) {
        // The account exists but was never confirmed: finish verification.
        context.go(AppRoutes.verifyEmailFor(email));
      }
    }
    // On success the session changes and the router moves on by itself.
  }

  @override
  Widget build(BuildContext context) {
    final phoneAuth = ref.watch(appEnvProvider).phoneAuthEnabled;
    return FormPage(
      formKey: _formKey,
      fields: [
        Text('Welcome Back', style: AppTheme.h1),
        const SizedBox(height: 8),
        Text(
          'Sign in to open your Yatra Bharosa profile.',
          style: AppTheme.body,
        ),
        const SizedBox(height: 22),
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LabeledTextField(
                label: 'Email',
                controller: _email,
                hintText: 'you@example.com',
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: AuthValidators.email,
                enabled: !isSubmitting,
              ),
              const SizedBox(height: AppTheme.blockGap),
              LabeledTextField(
                label: 'Password',
                controller: _password,
                hintText: 'Your password',
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                validator: AuthValidators.loginPassword,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _signIn(),
                enabled: !isSubmitting,
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: isSubmitting
                ? null
                : () => context.go(AppRoutes.forgotPassword),
            style: TextButton.styleFrom(foregroundColor: AppColors.teal),
            child: const Text('Forgot password?'),
          ),
        ),
        FormErrorBanner(submitError),
      ],
      actions: [
        PrimaryButton(
          label: isSubmitting ? 'Signing in…' : 'Sign in',
          variant: PrimaryButtonVariant.filledNavy,
          onPressed: isSubmitting ? null : _signIn,
        ),
        if (phoneAuth) ...[
          const SizedBox(height: 10),
          PrimaryButton(
            label: 'Sign in with phone number',
            variant: PrimaryButtonVariant.outlinedNavy,
            onPressed: isSubmitting
                ? null
                : () => context.go(AppRoutes.loginPhone),
          ),
        ],
        const SizedBox(height: 10),
        SecondaryTextButton(
          label: 'New here? Create an account',
          onPressed: isSubmitting ? null : () => context.go(AppRoutes.register),
        ),
        SecondaryTextButton(
          label: '← Back',
          onPressed: isSubmitting ? null : () => context.go(AppRoutes.welcome),
        ),
      ],
    );
  }
}
