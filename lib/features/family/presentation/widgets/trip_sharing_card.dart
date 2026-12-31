import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../trips/domain/entities/recorded_trip.dart';
import '../../../trips/domain/tracking/trip_format.dart';
import '../../../trips/presentation/controllers/trip_tracking_controllers.dart';
import '../../../trips/presentation/widgets/recorded_trip_widgets.dart';
import '../../domain/entities/family_member.dart';
import '../../family_di.dart';
import '../controllers/family_controllers.dart';
import '../../domain/sharing/sync_status.dart';
import '../controllers/sharing_controllers.dart';
import 'sharing_widgets.dart';

/// Family sharing of the trip being recorded: who can follow it, when the
/// server last received points, how many wait on the phone, and Start /
/// change / Stop sharing.
class TripSharingCard extends ConsumerStatefulWidget {
  const TripSharingCard({super.key, required this.trip});

  final RecordedTrip trip;

  @override
  ConsumerState<TripSharingCard> createState() => _TripSharingCardState();
}

class _TripSharingCardState extends ConsumerState<TripSharingCard> {
  bool _busy = false;
  String? _error;

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = ErrorMapper.map(error).userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share({Set<String> current = const {}}) => _guard(() async {
    final guardians = await ref.read(myGuardiansProvider.future);
    if (!mounted) return;
    if (guardians.isEmpty) {
      setState(
        () => _error =
            'You have no family members yet. Invite someone first, then '
            'share the trip with them.',
      );
      return;
    }
    final chosen = await showGuardianPicker(
      context,
      guardians: guardians,
      // After a failed share, the people chosen at the start are preselected.
      initial: (current.isEmpty ? widget.trip.shareWith : current).intersection(
        {for (final g in guardians) g.userId},
      ),
    );
    if (chosen == null || chosen.isEmpty) return;
    await ref.read(tripShareSyncProvider).startSharing(widget.trip, chosen);
    ref.invalidate(tripSharedWithProvider(widget.trip.id));
  });

  Future<void> _stop() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop sharing?'),
        content: const Text(
          'Your family will no longer see this trip. Recording continues on '
          'your phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep sharing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Stop sharing'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _guard(
      () => ref.read(tripShareSyncProvider).stopSharing(widget.trip.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final now = ref.watch(clockTickProvider).value ?? DateTime.now();
    final state = trip.shareState;
    final sharing = state == ShareState.active;

    final (chip, tone) = switch (state) {
      ShareState.active => ('Shared', StatusChipTone.live),
      ShareState.stopPending ||
      ShareState.endPending => ('Stopping', StatusChipTone.warning),
      ShareState.none ||
      ShareState.stopped => ('Not shared', StatusChipTone.scheduled),
    };

    return AppCard(
      mode: AppMode.yatri,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Family sharing',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
              StatusChip(label: chip, tone: tone),
            ],
          ),
          const SizedBox(height: 8),
          if (sharing) ..._sharingDetails(trip, now),
          if (state == ShareState.stopPending || state == ShareState.endPending)
            Text(
              'Sharing will stop as soon as the phone is online. Until then '
              'your family still sees the last position they received.',
              style: AppTheme.body,
            ),
          if (state == ShareState.none || state == ShareState.stopped)
            Text(
              'Only you can see this trip. Share it so chosen family members '
              'can follow it live. They will see its route from the start, and '
              'can still open it after it ends.',
              style: AppTheme.body,
            ),
          FormErrorBanner(_error),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!sharing && state != ShareState.stopPending)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.teal,
                  ),
                  onPressed: _busy ? null : _share,
                  icon: const Icon(Icons.share_location_rounded),
                  label: Text(_busy ? 'Sharing…' : 'Share with family'),
                ),
              if (sharing) ...[
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _share(
                          current:
                              ref.read(tripSharedWithProvider(trip.id)).value ??
                              const {},
                        ),
                  child: const Text('Change people'),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.red,
                  ),
                  onPressed: _busy ? null : _stop,
                  child: Text(_busy ? 'Working…' : 'Stop sharing'),
                ),
              ],
              if (!sharing)
                TextButton(
                  onPressed: () => context.push(AppRoutes.family),
                  child: const Text('Family'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _sharingDetails(RecordedTrip trip, DateTime now) {
    final pending = ref.watch(pendingUploadCountProvider(trip.id)).value ?? 0;
    final sharedWith = ref.watch(tripSharedWithProvider(trip.id)).value;
    final family =
        ref.watch(myGuardiansProvider).value ?? const <FamilyMember>[];
    final status = ref.watch(syncStatusProvider).value;
    final report = ref.watch(shareSyncReportsProvider).value?[trip.id];
    final names = sharedWith == null
        ? null
        : [
            for (final m in family)
              if (sharedWith.contains(m.userId)) m.name,
          ];
    final uploaded = trip.lastUploadedAt;
    final problem =
        status != null &&
        (status.state == SyncState.offline ||
            status.state == SyncState.retrying);
    return [
      TripInfoRow(
        label: 'Shared with',
        value: names == null || names.isEmpty ? 'Family' : names.join(', '),
      ),
      TripInfoRow(
        key: const Key('sync-state'),
        label: 'Upload',
        value: syncStateLabel(status, pending, now),
      ),
      TripInfoRow(
        label: 'Last synchronised',
        value: uploaded == null
            ? 'Not yet'
            : '${TripFormat.formatClock(uploaded)} '
                  '(${TripFormat.formatAgo(uploaded, now)})',
      ),
      TripInfoRow(
        label: 'Saved, not yet sent',
        value: pending == 0 ? 'None' : '$pending points',
      ),
      if (problem || report?.failure != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  (status?.lastFailure ?? report?.failure) is NetworkFailure
                      ? 'No internet. Points are kept on this phone in order '
                            'and sent automatically when the connection '
                            'returns. Your family sees the last position they '
                            'received, with its time.'
                      : 'Upload problem: '
                            '${(status?.lastFailure ?? report?.failure)?.userMessage}',
                  style: AppTheme.body.copyWith(color: AppColors.warning),
                ),
              ),
              TextButton(
                onPressed: () => ref
                    .read(syncSchedulerProvider)
                    ?.requestSync(immediate: true),
                child: const Text('Retry now'),
              ),
            ],
          ),
        ),
    ];
  }
}

/// One-line upload state for the traveller.
String syncStateLabel(SyncStatus? status, int pending, DateTime now) {
  String retryIn() {
    final next = status?.nextAttemptAt;
    if (next == null) return '';
    final s = next.difference(now).inSeconds;
    return s <= 0
        ? ', retrying now'
        : ', retry in ${s < 60 ? '$s s' : '${(s / 60).ceil()} min'}';
  }

  return switch (status?.state) {
    null => pending == 0 ? 'Up to date' : 'Waiting',
    SyncState.syncing => pending == 0 ? 'Checking…' : 'Uploading…',
    SyncState.offline => 'Offline${retryIn()}',
    SyncState.retrying => 'Failed${retryIn()}',
    SyncState.idle => pending == 0 ? 'Up to date' : 'Waiting',
  };
}
