import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/presentation/submit_mixin.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../auth_di.dart';
import '../../domain/validation/auth_validators.dart';
import '../controllers/session_controller.dart';

/// Confirms an email address with the code Supabase emailed.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.email});

  final String email;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen>
    with SubmitStateMixin<VerifyEmailScreen> {
  static const resendCooldown = 60;

  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  Timer? _timer;
  int _secondsLeft = resendCooldown;
  String? _info;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _secondsLeft = resendCooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft <= 1) timer.cancel();
      if (mounted) setState(() => _secondsLeft--);
    });
  }

  Future<void> _verify() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await submit(
      () => ref
          .read(authRepositoryProvider)
          .verifyEmail(
            email: widget.email,
            code: AuthValidators.normalizeCode(_code.text),
          ),
    );
    // On success the session changes and the router moves on by itself.
  }

  Future<void> _resend() async {
    final ok = await submit(
      () => ref
          .read(authRepositoryProvider)
          .resendVerificationEmail(widget.email),
    );
    if (ok) {
      _startCooldown();
      setState(() => _info = 'A new code is on its way.');
    }
  }

  Future<void> _leave() async {
    // Signed-in-but-unverified users must sign out; others just go back.
    if (ref.read(sessionProvider).value is NeedsVerification) {
      await submit(() => ref.read(sessionProvider.notifier).signOut());
    } else if (mounted) {
      context.go(AppRoutes.register);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canResend = _secondsLeft <= 0 && !isSubmitting;
    return FormPage(
      formKey: _formKey,
      fields: [
        Text('Check your email', style: AppTheme.h1),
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
          // A pasted " 123 456 " becomes "123456" before the length limit.
          inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'[\s-]'))],
          autofillHints: const ['oneTimeCode'],
          validator: AuthValidators.code,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _verify(),
          enabled: !isSubmitting,
        ),
        if (_info != null && submitError == null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _info!,
              style: AppTheme.body.copyWith(color: AppColors.tealDarkText),
            ),
          ),
        FormErrorBanner(submitError),
      ],
      actions: [
        PrimaryButton(
          label: isSubmitting ? 'Verifying…' : 'Verify email',
          variant: PrimaryButtonVariant.filledNavy,
          onPressed: isSubmitting ? null : _verify,
        ),
        const SizedBox(height: 10),
        SecondaryTextButton(
          label: _secondsLeft > 0
              ? 'Resend code in ${_secondsLeft}s'
              : 'Resend code',
          onPressed: canResend ? _resend : null,
        ),
        SecondaryTextButton(
          label: '← Use a different email',
          onPressed: isSubmitting ? null : _leave,
        ),
      ],
    );
  }
}
