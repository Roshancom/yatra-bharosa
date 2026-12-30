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
import '../../domain/validation/phone_number.dart';

/// Phone-number OTP sign-in. Only reachable when `PHONE_AUTH_ENABLED=true`
/// (an SMS provider is configured in Supabase Auth).
class PhoneLoginScreen extends ConsumerStatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  ConsumerState<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends ConsumerState<PhoneLoginScreen>
    with SubmitStateMixin<PhoneLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _phoneE164;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final phone = PhoneNumber.tryNormalize(_phone.text)!;
    final ok = await submit(
      () => ref.read(authRepositoryProvider).requestPhoneOtp(phone),
    );
    if (ok) setState(() => _phoneE164 = phone);
  }

  Future<void> _verify() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await submit(
      () => ref
          .read(authRepositoryProvider)
          .verifyPhoneOtp(phoneE164: _phoneE164!, code: _code.text),
    );
    // On success the session changes and the router moves on by itself.
  }

  @override
  Widget build(BuildContext context) {
    final awaitingCode = _phoneE164 != null;
    return FormPage(
      formKey: _formKey,
      fields: [
        Text('Sign in with phone', style: AppTheme.h1),
        const SizedBox(height: 8),
        Text(
          awaitingCode
              ? 'Enter the code we texted to $_phoneE164.'
              : 'We will text you a one-time code.',
          style: AppTheme.body,
        ),
        const SizedBox(height: 22),
        if (!awaitingCode)
          LabeledTextField(
            label: 'Phone number',
            controller: _phone,
            hintText: '+977 98XXXXXXXX',
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            validator: AuthValidators.requiredPhone,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _sendCode(),
            enabled: !isSubmitting,
          )
        else
          LabeledTextField(
            label: 'SMS code',
            controller: _code,
            hintText: 'code here ',
            keyboardType: TextInputType.number,
            maxLength: 10,
            autofillHints: const ['oneTimeCode'],
            validator: (v) => AuthValidators.code(v, source: 'text message'),
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _verify(),
            enabled: !isSubmitting,
          ),
        FormErrorBanner(submitError),
      ],
      actions: [
        PrimaryButton(
          label: awaitingCode
              ? (isSubmitting ? 'Verifying…' : 'Verify code')
              : (isSubmitting ? 'Sending…' : 'Send code'),
          variant: PrimaryButtonVariant.filledNavy,
          onPressed: isSubmitting ? null : (awaitingCode ? _verify : _sendCode),
        ),
        const SizedBox(height: 10),
        SecondaryTextButton(
          label: awaitingCode
              ? '← Use a different number'
              : '← Back to sign in',
          onPressed: isSubmitting
              ? null
              : () => awaitingCode
                    ? setState(() {
                        _phoneE164 = null;
                        _code.clear();
                      })
                    : context.go(AppRoutes.login),
        ),
      ],
    );
  }
}
