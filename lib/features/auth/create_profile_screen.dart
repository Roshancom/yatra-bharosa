import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashed_border.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/app_providers.dart';
import '../../data/models.dart';

/// Screen 2: Mandatory profile creation step before entering Home.
class CreateProfileScreen extends ConsumerStatefulWidget {
  const CreateProfileScreen({super.key});

  @override
  ConsumerState<CreateProfileScreen> createState() =>
      _CreateProfileScreenState();
}

class _CreateProfileScreenState extends ConsumerState<CreateProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _cityController;
  late final TextEditingController _emergencyController;
  bool _hasPhoto = false;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(userProfileProvider);
    final defaults = ref.read(tripRepositoryProvider).getDefaultProfile();
    _nameController = TextEditingController(
      text: existing?.fullName ?? defaults.fullName,
    );
    _phoneController = TextEditingController(
      text: existing?.phoneNumber ?? defaults.phoneNumber,
    );
    _cityController = TextEditingController(
      text: existing?.city ?? defaults.city,
    );
    _emergencyController = TextEditingController(
      text: existing?.emergencyContact ?? '',
    );
    _hasPhoto = existing?.hasPhoto ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    _emergencyController.dispose();
    super.dispose();
  }

  void _saveAndContinue() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final emergency = _emergencyController.text.trim();
    ref.read(userProfileProvider.notifier).saveProfile(
          UserProfile(
            fullName: _nameController.text.trim(),
            phoneNumber: _phoneController.text.trim(),
            city: _cityController.text.trim(),
            emergencyContact: emergency.isEmpty ? null : emergency,
            hasPhoto: _hasPhoto,
          ),
        );
    final mode = ref.read(appModeProvider);
    final activeTrip = ref.read(activeTripProvider);
    if (mode == AppMode.abhibhavak) {
      context.go('/abhibhavak');
    } else if (activeTrip != null) {
      context.go('/yatri/live');
    } else {
      context.go('/yatri');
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
                  minHeight: constraints.maxHeight -
                      AppTheme.screenTopPadding -
                      AppTheme.screenBottomPadding,
                ),
                child: IntrinsicHeight(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Step 1 of 1',
                          style: AppTheme.body,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Create your profile',
                          style: AppTheme.h1,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your family finds you by phone number. You can be a Yatri or an Abhibhavak anytime.',
                          style: AppTheme.body,
                        ),
                        const SizedBox(height: 22),
                        Center(
                          child: _PhotoPickerCircle(
                            hasPhoto: _hasPhoto,
                            initial: _nameController.text.trim().isEmpty
                                ? 'S'
                                : _nameController.text.trim()[0].toUpperCase(),
                            onTap: () {
                              setState(() {
                                _hasPhoto = !_hasPhoto;
                              });
                            },
                          ),
                        ),
                        const SizedBox(height: 22),
                        _LabeledField(
                          label: 'Full name',
                          controller: _nameController,
                          hintText: 'Sita Sharma',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Enter your full name'
                              : null,
                        ),
                        const SizedBox(height: AppTheme.blockGap),
                        _LabeledField(
                          label: 'Phone number',
                          controller: _phoneController,
                          hintText: '+977 98XXXXXXXX',
                          keyboardType: TextInputType.phone,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Enter your phone number'
                              : null,
                        ),
                        const SizedBox(height: AppTheme.blockGap),
                        _LabeledField(
                          label: 'City',
                          controller: _cityController,
                          hintText: 'Kathmandu',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Enter your city'
                              : null,
                        ),
                        const SizedBox(height: AppTheme.blockGap),
                        _LabeledField(
                          label: 'Emergency contact (optional)',
                          controller: _emergencyController,
                          hintText: 'Phone number',
                          keyboardType: TextInputType.phone,
                        ),
                        const Spacer(),
                        const SizedBox(height: 24),
                        PrimaryButton(
                          label: 'Save and continue',
                          variant: PrimaryButtonVariant.filledNavy,
                          onPressed: _saveAndContinue,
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

class _PhotoPickerCircle extends StatelessWidget {
  const _PhotoPickerCircle({
    required this.hasPhoto,
    required this.initial,
    required this.onTap,
  });

  final bool hasPhoto;
  final String initial;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 96,
        height: 96,
        child: CustomPaint(
          painter: const DashedBorderPainter(
            color: AppColors.teal,
            strokeWidth: 2,
            dashLength: 5,
            gapLength: 4,
            isCircle: true,
          ),
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: hasPhoto ? AppColors.tealLight : AppColors.cardTint,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: hasPhoto
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        initial,
                        style: GoogleFonts.inter(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: AppColors.tealDarkText,
                        ),
                      ),
                      Text(
                        'Selected',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.tealDarkText,
                        ),
                      ),
                    ],
                  )
                : Text(
                    'Add photo',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.teal,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.controller,
    required this.hintText,
    this.keyboardType,
    this.validator,
  });

  final String label;
  final TextEditingController controller;
  final String hintText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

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
