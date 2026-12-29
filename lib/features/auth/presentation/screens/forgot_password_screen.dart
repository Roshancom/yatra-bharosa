import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/presentation/submit_mixin.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../auth_di.dart';
import '../../domain/validation/auth_validators.dart';

/// Step 1 of a password reset: emails a code to the address.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen>
    with SubmitStateMixin<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final email = _email.text.trim();
    final ok = await submit(
      () => ref.read(authRepositoryProvider).sendPasswordResetCode(email),
    );
    if (ok && mounted) context.go(AppRoutes.resetPasswordFor(email));
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      formKey: _formKey,
      fields: [
        Text('Reset your password', style: AppTheme.h1),
        const SizedBox(height: 8),
        Text(
          'Enter your email and we will send you a code to choose a new password.',
          style: AppTheme.body,
        ),
        const SizedBox(height: 22),
        LabeledTextField(
          label: 'Email',
          controller: _email,
          hintText: 'you@example.com',
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          validator: AuthValidators.email,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _send(),
          enabled: !isSubmitting,
        ),
        FormErrorBanner(submitError),
      ],
      actions: [
        PrimaryButton(
          label: isSubmitting ? 'Sending…' : 'Send code',
          variant: PrimaryButtonVariant.filledNavy,
          onPressed: isSubmitting ? null : _send,
        ),
        const SizedBox(height: 10),
        SecondaryTextButton(
          label: '← Back to sign in',
          onPressed: isSubmitting ? null : () => context.go(AppRoutes.login),
        ),
      ],
    );
  }
}
