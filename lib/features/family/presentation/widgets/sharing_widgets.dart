import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/avatar_palette.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/person_tile.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../profile_photo/profile_photo_di.dart';
import '../../domain/entities/family_member.dart';
import '../../domain/entities/shared_trip.dart';
import '../../domain/repositories/shared_trip_repository.dart';
import '../controllers/shared_trip_controllers.dart';

/// Realtime connection plus how fresh the traveller's data is.
class LiveStatusChip extends StatelessWidget {
  const LiveStatusChip({
    super.key,
    required this.connection,
    required this.freshness,
    this.catchingUp = false,
  });

  final LiveConnection connection;
  final TravellerFreshness freshness;

  /// Old points are arriving after a time offline (never shown as live).
  final bool catchingUp;

  @override
  Widget build(BuildContext context) {
    final (label, tone, icon) = switch ((connection, freshness)) {
      (LiveConnection.live, _) when catchingUp => (
        'Catching up',
        StatusChipTone.warning,
        Icons.cloud_sync_rounded,
      ),
      (LiveConnection.offline, _) => (
        'Reconnecting',
        StatusChipTone.offline,
        Icons.cloud_off_rounded,
      ),
      (LiveConnection.connecting, _) => (
        'Connecting',
        StatusChipTone.scheduled,
        Icons.sync_rounded,
      ),
      (LiveConnection.live, TravellerFreshness.current) => (
        'Live',
        StatusChipTone.live,
        Icons.wifi_tethering_rounded,
      ),
      (LiveConnection.live, TravellerFreshness.delayed) => (
        'Delayed',
        StatusChipTone.warning,
        Icons.schedule_rounded,
      ),
      (LiveConnection.live, _) => (
        'No recent update',
        StatusChipTone.warning,
        Icons.signal_cellular_connected_no_internet_0_bar_rounded,
      ),
    };
    return StatusChip(label: label, tone: tone, icon: icon);
  }
}

/// Active / Completed / Incomplete / Cancelled.
class SharedTripStatusChip extends StatelessWidget {
  const SharedTripStatusChip({super.key, required this.status});

  final SharedTripStatus status;

  @override
  Widget build(BuildContext context) => switch (status) {
    SharedTripStatus.active => const StatusChip(
      label: 'Active',
      tone: StatusChipTone.live,
    ),
    SharedTripStatus.completed => const StatusChip(
      label: 'Completed',
      tone: StatusChipTone.scheduled,
    ),
    SharedTripStatus.incomplete => const StatusChip(
      label: 'Incomplete',
      tone: StatusChipTone.warning,
    ),
    SharedTripStatus.cancelled => const StatusChip(
      label: 'Cancelled',
      tone: StatusChipTone.warning,
    ),
  };
}

/// Multi-select list of the traveller's family (guardians), for sharing.
class GuardianChooser extends ConsumerWidget {
  const GuardianChooser({
    super.key,
    required this.guardians,
    required this.selected,
    required this.onToggle,
  });

  final List<FamilyMember> guardians;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    children: [
      for (var i = 0; i < guardians.length; i++) ...[
        PersonTile(
          name: guardians[i].name,
          photo: watchPhotoThumbnail(ref, guardians[i].photoPath),
          subtitle: guardians[i].subtitle,
          avatarColor: AvatarPalette.at(i),
          isSelected: selected.contains(guardians[i].userId),
          trailingText: selected.contains(guardians[i].userId)
              ? 'Sharing'
              : 'Share',
          onTap: () => onToggle(guardians[i].userId),
        ),
        if (i < guardians.length - 1) const SizedBox(height: 10),
      ],
    ],
  );
}

/// Bottom sheet to pick who sees a trip. Returns the chosen user ids.
Future<Set<String>?> showGuardianPicker(
  BuildContext context, {
  required List<FamilyMember> guardians,
  Set<String> initial = const {},
}) => showModalBottomSheet<Set<String>>(
  context: context,
  isScrollControlled: true,
  backgroundColor: AppColors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (context) =>
      _GuardianPickerSheet(guardians: guardians, initial: initial),
);

class _GuardianPickerSheet extends StatefulWidget {
  const _GuardianPickerSheet({required this.guardians, required this.initial});

  final List<FamilyMember> guardians;
  final Set<String> initial;

  @override
  State<_GuardianPickerSheet> createState() => _GuardianPickerSheetState();
}

class _GuardianPickerSheetState extends State<_GuardianPickerSheet> {
  late Set<String> _selected = {...widget.initial};

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Share this trip with family', style: AppTheme.h1),
          const SizedBox(height: 6),
          Text(
            'They will see your live position until the trip ends, and can '
            'still open its route afterwards.',
            style: AppTheme.body,
          ),
          const SizedBox(height: 14),
          Flexible(
            child: SingleChildScrollView(
              child: GuardianChooser(
                guardians: widget.guardians,
                selected: _selected,
                onToggle: (id) => setState(
                  () => _selected = _selected.contains(id)
                      ? ({..._selected}..remove(id))
                      : {..._selected, id},
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.teal,
                minimumSize: const Size.fromHeight(AppTheme.buttonMinHeight),
              ),
              onPressed: _selected.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(_selected),
              child: Text(
                _selected.isEmpty
                    ? 'Choose at least one person'
                    : 'Share with ${_selected.length}',
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
