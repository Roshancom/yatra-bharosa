import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/presentation/avatar_palette.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/mode_switch.dart';
import '../../../../core/widgets/person_tile.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../profile_photo/profile_photo_di.dart';
import '../../../settings/presentation/app_mode_controller.dart';
import '../../../trips/domain/tracking/trip_format.dart';
import '../../../trips/presentation/controllers/trip_tracking_controllers.dart';
import '../../../trips/presentation/widgets/recorded_trip_widgets.dart';
import '../../domain/entities/family_member.dart';
import '../controllers/family_controllers.dart';
import '../controllers/shared_trip_controllers.dart';
import '../widgets/sharing_widgets.dart';

/// Abhibhavak home: every trip family members shared with me, active first,
/// then everyone I follow.
class SharedTripsScreen extends ConsumerWidget {
  const SharedTripsScreen({super.key});

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    FamilyMember member,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${member.name}?'),
        content: const Text('You will no longer see their trips.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      await ref.read(unfollowProvider.notifier).unfollow(member);
      message = '${member.name} removed.';
    } catch (error) {
      message =
          '${member.name} was not removed. '
          '${ErrorMapper.map(error).userMessage}';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final activeTrip = ref.watch(currentTripProvider).value;
    final shared = ref.watch(sharedWithMeProvider);
    final notifier = ref.read(sharedWithMeProvider.notifier);
    final now = ref.watch(clockTickProvider).value ?? DateTime.now();
    final following = ref.watch(followingProvider);
    final followed = following ?? const <FamilyMember>[];
    final familyError = ref.watch(familyMembersProvider).error;
    final removing = ref.watch(unfollowProvider.select((u) => u.removing));

    Future<void> refresh() {
      ref.invalidate(familyMembersProvider);
      return notifier.refresh();
    }

    List<Widget> section(String title, Iterable<SharedTripItem> items) => [
      if (items.isNotEmpty) ...[
        Text(title.toUpperCase(), style: AppTheme.labelUppercase),
        const SizedBox(height: 10),
        for (final item in items) ...[
          _SharedTripCard(
            item: item,
            now: now,
            color: AvatarPalette.at(item.trip.travellerId.hashCode),
            onTap: () => context.go(AppRoutes.abhibhavakMap(item.trip.id)),
          ),
          const SizedBox(height: AppTheme.blockGap),
        ],
      ],
    ];

    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.screenHorizontalPadding,
          AppTheme.screenTopPadding,
          AppTheme.screenHorizontalPadding,
          AppTheme.screenBottomPadding,
        ),
        children: [
          ModeSwitch(
            mode: mode,
            onChanged: (nextMode) {
              ref.read(appModeProvider.notifier).setMode(nextMode);
              if (nextMode == AppMode.yatri) {
                context.go(
                  activeTrip != null ? AppRoutes.yatriLive : AppRoutes.yatri,
                );
              }
            },
          ),
          const SizedBox(height: 18),
          if (followed.isEmpty) ...[
            Text('Shared with you', style: AppTheme.h1),
            const SizedBox(height: 8),
            Text(
              'Trips your family has shared with you.',
              style: AppTheme.body,
            ),
            const SizedBox(height: 18),
          ] else if (shared.items?.isNotEmpty ?? false) ...[
            Text('Shared trip with you', style: AppTheme.h1),
            const SizedBox(height: 18),
          ],
          ...switch (shared) {
            SharedWithMe(items: null, :final failure?) => [
              ErrorStateView(failure: failure, onRetry: refresh),
            ],
            SharedWithMe(items: null) => [
              const LoadingStateView(message: 'Loading shared trips…'),
            ],
            SharedWithMe(:final items!, :final failure) => [
              if (failure != null) ...[
                NoticeBanner(
                  icon: Icons.cloud_off_rounded,
                  message:
                      'This list may be out of date. ${failure.userMessage}',
                  actionLabel: 'Retry',
                  onAction: refresh,
                ),
                const SizedBox(height: AppTheme.blockGap),
              ],
              if (following == null && familyError != null) ...[
                NoticeBanner(
                  icon: Icons.cloud_off_rounded,
                  message:
                      'The people you follow could not be loaded. '
                      '${ErrorMapper.map(familyError).userMessage}',
                  actionLabel: 'Retry',
                  onAction: refresh,
                ),
                const SizedBox(height: AppTheme.blockGap),
              ],
              if (items.isEmpty &&
                  following == null &&
                  familyError == null) ...[
                const LoadingStateView(message: 'Loading family…'),
              ] else if (items.isEmpty && followed.isEmpty) ...[
                // Not when it is only unknown whom I follow.
                if (following != null)
                  const EmptyStateView(
                    icon: Icons.people_outline_rounded,
                    title: 'No trips shared with you',
                    message:
                        'When a family member shares a trip with you, it shows '
                        'here. To become family, enter their invite code.',
                  ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: 'Family & invite codes',
                  variant: PrimaryButtonVariant.outlinedNavy,
                  onPressed: () => context.push(AppRoutes.family),
                ),
              ] else ...[
                ...section('Active now', shared.active),
                ...section('Past trips', shared.past),
                if (followed.isEmpty)
                  TextButton(
                    onPressed: () => context.push(AppRoutes.family),
                    child: const Text('Family & invite codes'),
                  ),
              ],
            ],
          },
          if (followed.isNotEmpty) ...[
            if (shared.items?.isNotEmpty ?? true) const SizedBox(height: 8),
            Text('Following', style: AppTheme.h1),
            const SizedBox(height: 18),
            for (final member in followed) ...[
              _FollowingTile(
                member: member,
                onRemove: removing.contains(member.linkId)
                    ? null
                    : () => _remove(context, ref, member),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Family & invite codes',
              variant: PrimaryButtonVariant.outlinedNavy,
              onPressed: () => context.push(AppRoutes.family),
            ),
          ],
        ],
      ),
    );
  }
}

/// Someone I follow: photo or initial, name, and what is known of relation
/// and contact number.
class _FollowingTile extends ConsumerWidget {
  const _FollowingTile({required this.member, required this.onRemove});

  final FamilyMember member;

  /// Null while the removal is running.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final relation = member.relation?.trim() ?? '';
    final phone = member.contactPhone?.trim() ?? '';
    return PersonTile(
      name: member.name,
      photo: watchPhotoThumbnail(ref, member.photoPath),
      // The relation is what the traveller called me in the invite.
      subtitle: [
        if (relation.isNotEmpty) 'Added you as: $relation',
        if (phone.isNotEmpty) 'Contact: $phone',
      ].join('\n'),
      avatarColor: AvatarPalette.at(member.userId.hashCode),
      trailing: TextButton(
        onPressed: onRemove,
        style: TextButton.styleFrom(foregroundColor: AppColors.red),
        child: Text(
          onRemove == null ? 'Removing…' : 'Remove',
          semanticsLabel: 'Remove ${member.name}',
        ),
      ),
    );
  }
}

class _SharedTripCard extends StatelessWidget {
  const _SharedTripCard({
    required this.item,
    required this.now,
    required this.color,
    required this.onTap,
  });

  final SharedTripItem item;
  final DateTime now;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final trip = item.trip;
    final view = SharedTripView(trip: trip);
    final positionAt = view.positionAt;
    final fresh = view.freshnessAt(now);
    final catchingUp = view.isCatchingUpAt(now);
    return AppCard(
      mode: AppMode.abhibhavak,
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PersonAvatar(
                initial: item.name.isEmpty ? '?' : item.name[0].toUpperCase(),
                color: color,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.name,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SharedTripStatusChip(status: trip.status),
            ],
          ),
          const SizedBox(height: 10),
          TripInfoRow(label: 'From', value: trip.originLabel),
          TripInfoRow(label: 'Destination', value: trip.destinationLabel),
          TripInfoRow(
            label: 'Started',
            value: TripFormat.formatDateTime(trip.startedAt),
          ),
          if (!trip.isActive && trip.endedAt != null)
            TripInfoRow(
              label: 'Ended',
              value: TripFormat.formatDateTime(trip.endedAt!),
            ),
          // Where they are now: only while the trip is running.
          if (trip.isActive) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                StatusChip(
                  label: catchingUp
                      ? 'Catching up'
                      : switch (fresh) {
                          TravellerFreshness.current => 'Live',
                          TravellerFreshness.delayed => 'Delayed',
                          TravellerFreshness.stale => 'No recent update',
                          TravellerFreshness.unknown => 'Waiting',
                        },
                  tone: fresh == TravellerFreshness.current && !catchingUp
                      ? StatusChipTone.live
                      : StatusChipTone.warning,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    positionAt == null
                        ? 'No location received yet'
                        : 'Position from ${TripFormat.formatClock(positionAt)} '
                              '(${TripFormat.formatAgo(positionAt, now)})',
                    style: AppTheme.body,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
