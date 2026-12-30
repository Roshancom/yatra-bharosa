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
import '../controllers/session_controller.dart';

/// Step 2 of a password reset: the emailed code plus the new password.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, required this.email});

  final String email;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen>
    with SubmitStateMixin<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await submit(() async {
      await ref
          .read(authRepositoryProvider)
          .resetPassword(
            email: widget.email,
            code: _code.text,
            newPassword: _password.text,
          );
      // Auth events were held back during the reset; pick up the new session.
      await ref.read(sessionProvider.notifier).refresh();
    });
    // On success the router moves on by itself.
    if (!ok) return;
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      formKey: _formKey,
      fields: [
        Text('Choose a new password', style: AppTheme.h1),
        const SizedBox(height: 8),
        Text(
          widget.email.isEmpty
              ? 'Enter the code we emailed you.'
              : 'Enter the code we sent to ${widget.email}.',
          style: AppTheme.body,
        ),
        const SizedBox(height: 22),
        LabeledTextField(
          label: 'Verification code',
          controller: _code,
          hintText: 'code here ',
          keyboardType: TextInputType.number,
          maxLength: 10,
          autofillHints: const ['oneTimeCode'],
          validator: AuthValidators.code,
          enabled: !isSubmitting,
        ),
        const SizedBox(height: AppTheme.blockGap),
        LabeledTextField(
          label: 'New password',
          controller: _password,
          hintText: 'At least 8 characters',
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          validator: AuthValidators.newPassword,
          enabled: !isSubmitting,
        ),
        const SizedBox(height: AppTheme.blockGap),
        LabeledTextField(
          label: 'Confirm new password',
          controller: _confirm,
          hintText: 'Repeat your password',
          obscureText: true,
          validator: AuthValidators.confirmPassword(() => _password.text),
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _reset(),
          enabled: !isSubmitting,
        ),
        FormErrorBanner(submitError),
      ],
      actions: [
        PrimaryButton(
          label: isSubmitting ? 'Saving…' : 'Save new password',
          variant: PrimaryButtonVariant.filledNavy,
          onPressed: isSubmitting ? null : _reset,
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
