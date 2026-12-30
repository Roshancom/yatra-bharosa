import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/presentation/submit_mixin.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../auth_di.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/validation/auth_validators.dart';

/// Creates an account with email and password. A verification code is emailed
/// next; the profile is created after the address is confirmed.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen>
    with SubmitStateMixin<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final email = _email.text.trim();
    SignUpOutcome? outcome;
    final ok = await submit(() async {
      outcome = await ref
          .read(authRepositoryProvider)
          .signUpWithEmail(email: email, password: _password.text);
    });
    if (!ok) return;
    TextInput.finishAutofillContext();
    if (outcome == SignUpOutcome.verificationRequired && mounted) {
      context.go(AppRoutes.verifyEmailFor(email));
    }
    // SignUpOutcome.signedIn: the session changes and the router moves on.
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      formKey: _formKey,
      fields: [
        Text('Create your account', style: AppTheme.h1),
        const SizedBox(height: 8),
        Text(
          'We will email you a code to confirm your address.',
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
                hintText: 'At least 8 characters',
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                validator: AuthValidators.newPassword,
                enabled: !isSubmitting,
              ),
              const SizedBox(height: AppTheme.blockGap),
              LabeledTextField(
                label: 'Confirm password',
                controller: _confirm,
                hintText: 'Repeat your password',
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                validator: AuthValidators.confirmPassword(() => _password.text),
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _register(),
                enabled: !isSubmitting,
              ),
            ],
          ),
        ),
        FormErrorBanner(submitError),
      ],
      actions: [
        PrimaryButton(
          label: isSubmitting ? 'Creating account…' : 'Create account',
          variant: PrimaryButtonVariant.filledNavy,
          onPressed: isSubmitting ? null : _register,
        ),
        const SizedBox(height: 10),
        SecondaryTextButton(
          label: 'Already have an account? Sign in',
          onPressed: isSubmitting ? null : () => context.go(AppRoutes.login),
        ),
        SecondaryTextButton(
          label: '← Back',
          onPressed: isSubmitting ? null : () => context.go(AppRoutes.welcome),
        ),
      ],
    );
  }
}
