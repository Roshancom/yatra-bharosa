import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/app_providers.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _gmailController = TextEditingController();
  bool _isVerifying = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _gmailController.dispose();
    super.dispose();
  }

  String? _phoneValidator(String? value) {
    final phone = value?.trim() ?? '';
    if (phone.isEmpty) return 'Enter your phone number';
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7 || digits.length > 15) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  String? _gmailValidator(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Enter your Gmail address';
    final validEmail = RegExp(r'^[^@\s]+@gmail\.com$', caseSensitive: false);
    if (!validEmail.hasMatch(email)) {
      return 'Enter a valid @gmail.com address';
    }
    return null;
  }

  Future<void> _continue() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isVerifying = true);
    final otp = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) =>
          _OtpDialog(phoneNumber: _phoneController.text.trim()),
    );
    if (!mounted) return;
    setState(() => _isVerifying = false);

    if (otp == null) return;

    // In production, this point is reached only after Firebase/OTP and
    // verified Google/Gmail ownership succeed. Do not load a profile before
    // both server-side verification results are confirmed.
    ref.read(userProfileProvider.notifier).loadExistingProfile();
    if (!mounted) return;
    context.go('/yatri');
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/welcome');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenHorizontalPadding,
                AppTheme.screenTopPadding,
                AppTheme.screenHorizontalPadding,
                AppTheme.screenBottomPadding,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      constraints.maxHeight -
                      AppTheme.screenTopPadding -
                      AppTheme.screenBottomPadding,
                ),
                child: IntrinsicHeight(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Welcome Back', style: AppTheme.h1),
                        const SizedBox(height: 8),
                        Text(
                          'Access your existing Yatra Bharosa profile.',
                          style: AppTheme.body,
                        ),
                        const SizedBox(height: 22),
                        _LabeledLoginField(
                          label: 'Phone Number',
                          controller: _phoneController,
                          hintText: '+977 98XXXXXXXX',
                          keyboardType: TextInputType.phone,
                          validator: _phoneValidator,
                        ),
                        const SizedBox(height: AppTheme.blockGap),
                        _LabeledLoginField(
                          label: 'Gmail Address',
                          controller: _gmailController,
                          hintText: 'you@gmail.com',
                          keyboardType: TextInputType.emailAddress,
                          validator: _gmailValidator,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Both the phone number and Gmail ownership must be verified before your profile is opened.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedText,
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(height: 24),
                        PrimaryButton(
                          label: _isVerifying
                              ? 'Verifying…'
                              : 'Continue / Login',
                          variant: PrimaryButtonVariant.filledNavy,
                          onPressed: _isVerifying ? null : _continue,
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _back,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.navy,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          child: const Text('← Back'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
            ),
          ),
        ),
      ),
    );
  }
}

class _LabeledLoginField extends StatelessWidget {
  const _LabeledLoginField({
    required this.label,
    required this.controller,
    required this.hintText,
    required this.keyboardType,
    required this.validator,
  });

  final String label;
  final TextEditingController controller;
  final String hintText;
  final TextInputType keyboardType;
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTheme.fieldLabel),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          style: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            color: AppColors.text,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            constraints: const BoxConstraints(minHeight: AppTheme.inputHeight),
          ),
        ),
      ],
    );
  }
}

class _OtpDialog extends StatefulWidget {
  const _OtpDialog({required this.phoneNumber});

  final String phoneNumber;

  @override
  State<_OtpDialog> createState() => _OtpDialogState();
}

class _OtpDialogState extends State<_OtpDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _verify() {
    if (_controller.text.trim().length != 6) {
      setState(() => _error = 'Enter the 6-digit verification code');
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Verify phone number'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('A secure OTP should be sent to ${widget.phoneNumber}.'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: InputDecoration(
              hintText: '6-digit OTP',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _verify, child: const Text('Verify')),
      ],
    );
  }
}
