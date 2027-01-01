import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/device/phone_dialer.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/presentation/avatar_palette.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/widgets/person_tile.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../profile_photo/profile_photo_di.dart';
import '../../../trips/domain/entities/recorded_trip.dart';
import '../../domain/entities/family_member.dart';
import '../../family_di.dart';
import '../controllers/family_controllers.dart';
import '../controllers/sharing_controllers.dart';
import 'sharing_widgets.dart';

/// Who can follow a trip, and whether more family could be added.
typedef TripSharing = ({
  /// Null when the trip is not shared with anyone. While the family list is
  /// loading or unavailable the value has no people yet.
  AsyncValue<List<FamilyMember>>? people,
  bool canAdd,
});

TripSharing watchTripSharing(WidgetRef ref, RecordedTrip trip) {
  final family = ref.watch(myGuardiansProvider);
  if (trip.shareState != ShareState.active) return (people: null, canAdd: true);
  // Offline, the people saved with the trip stand in for the server's answer.
  final answer = ref.watch(tripSharedWithProvider(trip.id));
  final server = answer.hasError ? null : answer.value;
  final ids = server ?? trip.shareWith;
  final people = family.whenData(
    (all) => [
      for (final m in all)
        if (ids.contains(m.userId)) m,
    ],
  );
  // Nobody left, for example after removing them from the family.
  final nobody =
      (server?.isEmpty ?? false) ||
      (ids.isNotEmpty && (people.value?.isEmpty ?? false));
  if (nobody) return (people: null, canAdd: true);
  final everyone = family.value ?? const <FamilyMember>[];
  return (people: people, canAdd: everyone.any((m) => !ids.contains(m.userId)));
}

/// The family members the trip is shared with, one per row.
class TripSharedWithCard extends ConsumerWidget {
  const TripSharedWithCard({super.key, required this.people});

  final AsyncValue<List<FamilyMember>> people;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = people.value ?? const <FamilyMember>[];
    return AppCard(
      mode: AppMode.yatri,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Shared with',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          if (list.isEmpty) ...[
            const SizedBox(height: 8),
            Text(
              people.hasError
                  ? 'This trip is shared, but the names could not be loaded.'
                  : 'Loading family…',
              style: AppTheme.body,
            ),
          ],
          for (final (i, member) in list.indexed) ...[
            const SizedBox(height: 10),
            PersonTile(
              name: member.name,
              photo: watchPhotoThumbnail(ref, member.photoPath),
              subtitle: [
                if (_filled(member.relation)) member.relation!.trim(),
                if (_filled(member.contactPhone))
                  'Contact: ${member.contactPhone}',
                if (_filled(member.emergencyPhone))
                  'Emergency: ${member.emergencyPhone}',
              ].join('\n'),
              avatarColor: AvatarPalette.at(i),
              trailing: const Icon(Icons.call_rounded, color: AppColors.teal),
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => _CallFamilyDialog(member: member),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

bool _filled(String? value) => value != null && value.trim().isNotEmpty;

/// Offers to dial [member]'s numbers. The user places the call.
class _CallFamilyDialog extends ConsumerStatefulWidget {
  const _CallFamilyDialog({required this.member});

  final FamilyMember member;

  @override
  ConsumerState<_CallFamilyDialog> createState() => _CallFamilyDialogState();
}

class _CallFamilyDialogState extends ConsumerState<_CallFamilyDialog> {
  bool _failed = false;

  Future<void> _dial(String number) async {
    final opened = await ref.read(phoneDialerProvider)(number);
    if (!mounted) return;
    if (opened) {
      Navigator.of(context).pop();
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contact = widget.member.contactPhone;
    final emergency = widget.member.emergencyPhone;
    return AlertDialog(
      backgroundColor: AppColors.white,
      title: Text(widget.member.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_filled(contact) && !_filled(emergency))
            Text('No phone number available', style: AppTheme.body),
          if (_filled(contact))
            PrimaryButton(
              label: 'Call family',
              variant: PrimaryButtonVariant.filledTeal,
              onPressed: () => _dial(contact!),
            ),
          if (_filled(contact) && _filled(emergency))
            const SizedBox(height: 10),
          if (_filled(emergency))
            PrimaryButton(
              label: 'Call emergency number',
              variant: PrimaryButtonVariant.outlinedNavy,
              onPressed: () => _dial(emergency!),
            ),
          if (_failed) ...[
            const SizedBox(height: 10),
            Text(
              'The phone dialer could not be opened on this device.',
              style: AppTheme.body,
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

/// Lets the traveller add people who can follow [trip], or add family first when
/// nobody is connected yet.
class ShareWithFamilyButton extends ConsumerStatefulWidget {
  const ShareWithFamilyButton({super.key, required this.trip});

  final RecordedTrip trip;

  @override
  ConsumerState<ShareWithFamilyButton> createState() =>
      _ShareWithFamilyButtonState();
}

class _ShareWithFamilyButtonState extends ConsumerState<ShareWithFamilyButton> {
  bool _busy = false;
  String? _error;

  Future<void> _share() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Sharing may remove this button, so take it first.
      final sync = ref.read(tripShareSyncProvider);
      final guardians = await ref.read(myGuardiansProvider.future);
      if (!mounted) return;
      if (guardians.isEmpty) {
        context.push(AppRoutes.family);
        return;
      }
      // The server replaces the whole list, so those already included are
      // sent again. Asked now, not taken from an earlier answer.
      final family = {for (final g in guardians) g.userId};
      final included = widget.trip.shareState == ShareState.active
          ? (await ref
                    .read(tripSharingRemoteProvider)
                    .sharedWith(widget.trip.id))
                .intersection(family)
          : const <String>{};
      if (!mounted) return;
      final chosen = await showGuardianPicker(
        context,
        guardians: [
          for (final g in guardians)
            if (!included.contains(g.userId)) g,
        ],
        // After a failed share, the people chosen at the start are preselected.
        initial: widget.trip.shareWith
            .intersection(family)
            .difference(included),
      );
      if (chosen == null || chosen.isEmpty) return;
      await sync.startSharing(widget.trip, {...included, ...chosen});
      if (mounted) ref.invalidate(tripSharedWithProvider(widget.trip.id));
    } catch (error) {
      if (mounted) setState(() => _error = ErrorMapper.map(error).userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Loads the family list now, so the picker opens without waiting.
    ref.watch(myGuardiansProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FormErrorBanner(_error),
        if (_error != null) const SizedBox(height: 10),
        PrimaryButton(
          label: 'Share with family',
          variant: PrimaryButtonVariant.filledTeal,
          onPressed: _busy ? null : _share,
        ),
      ],
    );
  }
}
