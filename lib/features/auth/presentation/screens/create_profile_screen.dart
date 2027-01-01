import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../../core/presentation/submit_mixin.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/dashed_border.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../profile_photo/presentation/editable_profile_photo.dart';
import '../../../settings/presentation/app_mode_controller.dart';
import '../../../trips/presentation/controllers/trip_tracking_controllers.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/validation/auth_validators.dart';
import '../../domain/validation/phone_number.dart';
import '../controllers/session_controller.dart';

/// Creates the profile after sign-up, and edits it later from the Profile tab.
/// Saved to `public.profiles` through the session controller.
class CreateProfileScreen extends ConsumerStatefulWidget {
  const CreateProfileScreen({super.key});

  @override
  ConsumerState<CreateProfileScreen> createState() =>
      _CreateProfileScreenState();
}

class _CreateProfileScreenState extends ConsumerState<CreateProfileScreen>
    with SubmitStateMixin<CreateProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _city;
  late final TextEditingController _emergency;
  late final bool _isEditing;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(userProfileProvider);
    final account = ref.read(authUserProvider);
    _isEditing = existing != null;
    _name = TextEditingController(text: existing?.fullName ?? '');
    // A phone number proven by SMS login is the natural starting point.
    _phone = TextEditingController(
      text: existing?.phoneNumber ?? account?.phone ?? '',
    );
    _city = TextEditingController(text: existing?.city ?? '');
    _emergency = TextEditingController(text: existing?.emergencyContact ?? '');
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _emergency.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final draft = ProfileDraft(
      fullName: _name.text.trim(),
      phoneNumber: PhoneNumber.tryNormalize(_phone.text)!,
      city: _city.text.trim(),
      emergencyContact: PhoneNumber.tryNormalize(_emergency.text),
    );
    final ok = await submit(
      () => ref.read(sessionProvider.notifier).saveProfile(draft),
    );
    if (!ok || !mounted) return;
    final mode = ref.read(appModeProvider);
    final activeTrip = ref.read(currentTripProvider).value;
    if (mode == AppMode.abhibhavak) {
      context.go(AppRoutes.abhibhavak);
    } else if (activeTrip != null) {
      context.go(AppRoutes.yatriLive);
    } else {
      context.go(AppRoutes.yatri);
    }
  }

  Future<void> _cancel() async {
    if (_isEditing) {
      context.go(
        ref.read(appModeProvider) == AppMode.abhibhavak
            ? AppRoutes.abhibhavakProfile
            : AppRoutes.yatriProfile,
      );
    } else {
      await submit(() => ref.read(sessionProvider.notifier).signOut());
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(authUserProvider);
    return FormPage(
      formKey: _formKey,
      fields: [
        if (!_isEditing) Text('Step 1 of 1', style: AppTheme.body),
        const SizedBox(height: 6),
        Text(
          _isEditing ? 'Edit your profile' : 'Create your profile',
          style: AppTheme.h1,
        ),
        const SizedBox(height: 8),
        Text(
          'Your family finds you by phone number. You can be a Yatri or an '
          'Abhibhavak anytime.',
          style: AppTheme.body,
        ),
        if (account?.email != null) ...[
          const SizedBox(height: 6),
          Text('Signed in as ${account!.email}', style: AppTheme.body),
        ],
        const SizedBox(height: 22),
        Center(
          child: _isEditing
              ? EditableProfilePhoto(
                  initial: ref.watch(userProfileProvider)?.initial ?? '?',
                  color: AppColors.teal,
                  size: 96,
                )
              : _InitialAvatar(name: _name.text),
        ),
        const SizedBox(height: 22),
        LabeledTextField(
          label: 'Full name',
          controller: _name,
          hintText: 'Sita Sharma',
          autofillHints: const [AutofillHints.name],
          validator: AuthValidators.fullName,
          autocorrect: true,
          enabled: !isSubmitting,
        ),
        const SizedBox(height: AppTheme.blockGap),
        LabeledTextField(
          label: 'Phone number',
          controller: _phone,
          hintText: '+977 98XXXXXXXX',
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          validator: AuthValidators.requiredPhone,
          enabled: !isSubmitting,
        ),
        const SizedBox(height: AppTheme.blockGap),
        LabeledTextField(
          label: 'Permanent address',
          controller: _city,
          hintText: 'Kathmandu',
          validator: AuthValidators.city,
          autocorrect: true,
          enabled: !isSubmitting,
        ),
        const SizedBox(height: AppTheme.blockGap),
        LabeledTextField(
          label: 'Emergency contact (optional)',
          controller: _emergency,
          hintText: 'Phone number',
          keyboardType: TextInputType.phone,
          validator: AuthValidators.optionalPhone,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _save(),
          enabled: !isSubmitting,
        ),
        FormErrorBanner(submitError),
      ],
      actions: [
        PrimaryButton(
          label: isSubmitting ? 'Saving…' : 'Save and continue',
          variant: PrimaryButtonVariant.filledNavy,
          onPressed: isSubmitting ? null : _save,
        ),
        const SizedBox(height: 10),
        SecondaryTextButton(
          label: _isEditing ? 'Cancel' : 'Sign out',
          onPressed: isSubmitting ? null : _cancel,
        ),
      ],
    );
  }
}

/// Circle showing the user's initial. A photo can be added once the profile
/// exists.
class _InitialAvatar extends StatelessWidget {
  const _InitialAvatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    return SizedBox(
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
          decoration: const BoxDecoration(
            color: AppColors.tealLight,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: trimmed.isEmpty
              ? const Icon(
                  Icons.person_outline,
                  size: 36,
                  color: AppColors.teal,
                )
              : Text(
                  trimmed[0].toUpperCase(),
                  style: GoogleFonts.inter(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    color: AppColors.tealDarkText,
                  ),
                ),
        ),
      ),
    );
  }
}
