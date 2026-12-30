import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../../core/domain/app_mode.dart';
import '../../domain/entities/route_checkpoint.dart';
import '../../domain/entities/trip_enums.dart';
import '../../domain/entities/trip_notification_event.dart';

/// Displays connectivity tier (Online / SMS Fallback / Offline Buffer) & battery level.
class ConnectivityStatusCard extends StatelessWidget {
  const ConnectivityStatusCard({
    super.key,
    required this.mode,
    required this.connectivity,
    required this.batteryPercent,
    required this.lastSyncedLabel,
    this.unsyncedCount = 0,
    this.onChannelChanged,
  });

  final AppMode mode;
  final ConnectivityChannel connectivity;
  final int batteryPercent;
  final String lastSyncedLabel;
  final int unsyncedCount;
  final ValueChanged<ConnectivityChannel>? onChannelChanged;

  @override
  Widget build(BuildContext context) {
    final (chipLabel, tone, icon, description) = switch (connectivity) {
      ConnectivityChannel.online => (
        'Online',
        StatusChipTone.live,
        Icons.wifi_rounded,
        'Real-time internet sync · Last sync: $lastSyncedLabel',
      ),
      ConnectivityChannel.smsFallback => (
        'SMS Fallback',
        StatusChipTone.warning,
        Icons.sms_outlined,
        'No data · Sending checkpoint updates via SMS gateway',
      ),
      ConnectivityChannel.offlineBuffered => (
        'Offline',
        StatusChipTone.offline,
        Icons.cloud_off_rounded,
        unsyncedCount > 0
            ? '$unsyncedCount update(s) saved locally · Auto-syncs on reconnect'
            : 'No signal · Saving location packets on device',
      ),
    };

    final isLowBattery = batteryPercent <= 15;

    return AppCard(
      mode: mode,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusChip(label: chipLabel, tone: tone, icon: icon),
              const SizedBox(width: 8),
              StatusChip(
                label: '$batteryPercent%',
                tone: isLowBattery
                    ? StatusChipTone.offline
                    : StatusChipTone.scheduled,
                icon: isLowBattery
                    ? Icons.battery_alert_rounded
                    : Icons.battery_5_bar_rounded,
              ),
              const Spacer(),
              if (unsyncedCount > 0 &&
                  connectivity != ConnectivityChannel.online)
                Text(
                  '$unsyncedCount queued',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.warning,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
              color: AppColors.mutedText,
            ),
          ),
          if (onChannelChanged != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _ChannelTogglePill(
                  label: 'Online',
                  selected: connectivity == ConnectivityChannel.online,
                  onTap: () => onChannelChanged!(ConnectivityChannel.online),
                ),
                _ChannelTogglePill(
                  label: 'SMS fallback',
                  selected: connectivity == ConnectivityChannel.smsFallback,
                  onTap: () =>
                      onChannelChanged!(ConnectivityChannel.smsFallback),
                ),
                _ChannelTogglePill(
                  label: 'Offline',
                  selected: connectivity == ConnectivityChannel.offlineBuffered,
                  onTap: () =>
                      onChannelChanged!(ConnectivityChannel.offlineBuffered),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ChannelTogglePill extends StatelessWidget {
  const _ChannelTogglePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.navy : AppColors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.navy : AppColors.inputBorder,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.white : AppColors.mutedText,
          ),
        ),
      ),
    );
  }
}

/// Highway checkpoint progress card showing passed, current/delayed, and upcoming stops.
class CheckpointTimelineCard extends StatelessWidget {
  const CheckpointTimelineCard({
    super.key,
    required this.mode,
    required this.checkpoints,
  });

  final AppMode mode;
  final List<RouteCheckpoint> checkpoints;

  @override
  Widget build(BuildContext context) {
    if (checkpoints.isEmpty) return const SizedBox.shrink();

    return AppCard(
      mode: mode,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('HIGHWAY CHECKPOINTS', style: AppTheme.labelUppercase),
          const SizedBox(height: 12),
          for (var i = 0; i < checkpoints.length; i++)
            _CheckpointRow(
              checkpoint: checkpoints[i],
              isLast: i == checkpoints.length - 1,
            ),
        ],
      ),
    );
  }
}

class _CheckpointRow extends StatelessWidget {
  const _CheckpointRow({required this.checkpoint, required this.isLast});

  final RouteCheckpoint checkpoint;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final (dotColor, statusText, statusColor) = switch (checkpoint.status) {
      CheckpointStatus.passed => (
        AppColors.teal,
        checkpoint.passedAtLabel != null
            ? 'Passed · ${checkpoint.passedAtLabel}'
            : 'Passed',
        AppColors.tealDarkText,
      ),
      CheckpointStatus.current => (
        AppColors.navy,
        'Next · ETA ${checkpoint.expectedTimeLabel}',
        AppColors.navy,
      ),
      CheckpointStatus.delayed => (
        AppColors.warning,
        'Delayed · ETA ${checkpoint.expectedTimeLabel}',
        AppColors.warning,
      ),
      CheckpointStatus.upcoming => (
        AppColors.inputBorder,
        'Expected ${checkpoint.expectedTimeLabel}',
        AppColors.mutedText,
      ),
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: checkpoint.status == CheckpointStatus.upcoming
                        ? AppColors.white
                        : dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: dotColor, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: checkpoint.status == CheckpointStatus.passed
                          ? AppColors.teal
                          : AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          checkpoint.name,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                        Text(
                          statusText,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${checkpoint.distanceFromOriginKm} km',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Recent automated journey notifications (checkpoint crossed, battery, SOS, sync).
class TripEventsCard extends StatelessWidget {
  const TripEventsCard({super.key, required this.mode, required this.events});

  final AppMode mode;
  final List<TripNotificationEvent> events;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) return const SizedBox.shrink();

    final visible = events.take(4).toList();
    return AppCard(
      mode: mode,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SMART NOTIFICATIONS', style: AppTheme.labelUppercase),
          const SizedBox(height: 10),
          for (var i = 0; i < visible.length; i++) ...[
            _EventItem(event: visible[i]),
            if (i < visible.length - 1) ...[
              const SizedBox(height: 8),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}

class _EventItem extends StatelessWidget {
  const _EventItem({required this.event});

  final TripNotificationEvent event;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (event.type) {
      TripEventType.sosTriggered => (Icons.sos_rounded, AppColors.red),
      TripEventType.lowBattery ||
      TripEventType.delayedCheckpoint ||
      TripEventType.networkUnavailable ||
      TripEventType.smsDispatched => (
        Icons.warning_amber_rounded,
        AppColors.warning,
      ),
      TripEventType.checkpointCrossed ||
      TripEventType.tripStarted ||
      TripEventType.tripCompleted => (
        Icons.check_circle_outline_rounded,
        AppColors.teal,
      ),
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 17, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      event.title,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                  Text(
                    event.timestampLabel,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: AppColors.mutedText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                event.message,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: AppColors.mutedText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Shows the private family web tracking link sheet (Slide 6E).
Future<void> showFamilyTrackingLinkSheet(
  BuildContext context, {
  required String trackingLink,
  required String routeTitle,
  required String currentCheckpoint,
  required String expectedArrival,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.screenHorizontalPadding,
          20,
          AppTheme.screenHorizontalPadding,
          24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Family tracking link', style: AppTheme.h1),
            const SizedBox(height: 6),
            Text(
              'Share this private web link with family members. No app install is required to view route checkpoints and ETA.',
              style: AppTheme.body,
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardTint,
                borderRadius: BorderRadius.circular(AppTheme.inputRadius),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trackingLink,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$routeTitle · Near $currentCheckpoint · ETA $expectedArrival',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: AppTheme.buttonMinHeight,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy tracking link'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.teal,
                  foregroundColor: AppColors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
                  ),
                ),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: trackingLink));
                  Navigator.of(sheetContext).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Private family tracking link copied.'),
                      backgroundColor: AppColors.teal,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}
