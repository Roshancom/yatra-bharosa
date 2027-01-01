import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/presentation/avatar_palette.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/widgets/person_tile.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../trips/domain/tracking/trip_format.dart';
import '../../domain/entities/family_invite.dart';
import '../../../profile_photo/profile_photo_di.dart';
import '../../domain/entities/family_member.dart';
import '../../family_di.dart';
import '../controllers/family_controllers.dart';
import '../controllers/shared_trip_controllers.dart';

/// Family links: invite people who may follow my trips, accept someone's
/// invite, and remove links. Being family grants no location access by
/// itself: a trip is visible only while it is shared with that person.
class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  void _refresh(WidgetRef ref) {
    ref.invalidate(familyMembersProvider);
    ref.invalidate(pendingInvitesProvider);
    ref.invalidate(sharedWithMeProvider);
  }

  Future<void> _invite(BuildContext context, WidgetRef ref) async {
    final created = await showDialog<CreatedInvite>(
      context: context,
      builder: (context) => const _CreateInviteDialog(),
    );
    if (created == null || !context.mounted) return;
    ref.invalidate(pendingInvitesProvider);
    await showDialog<void>(
      context: context,
      builder: (context) => _InviteCodeDialog(invite: created),
    );
  }

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<InviteAcceptResult>(
      context: context,
      builder: (context) => const _AcceptInviteDialog(),
    );
    if (result == null || !context.mounted) return;
    if (result.status == InviteAcceptStatus.ok) _refresh(ref);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(result.message)));
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    FamilyMember member,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${member.name}?'),
        content: Text(
          member.role == FamilyRole.guardian
              ? '${member.name} will immediately lose access to any trip you '
                    'are sharing with them, and you cannot share with them '
                    'again without a new invite.'
              : 'You will stop seeing ${member.name}\'s shared trips at once.',
        ),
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
    await _run(
      context,
      () => ref.read(familyRepositoryProvider).removeLink(member.linkId),
      done: '${member.name} removed.',
    );
    _refresh(ref);
  }

  Future<void> _revokeInvite(
    BuildContext context,
    WidgetRef ref,
    PendingInvite invite,
  ) async {
    await _run(
      context,
      () => ref.read(familyRepositoryProvider).revokeInvite(invite.id),
      done: 'Invite for ${invite.label} cancelled.',
    );
    ref.invalidate(pendingInvitesProvider);
  }

  static Future<void> _run(
    BuildContext context,
    Future<void> Function() action, {
    required String done,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(ErrorMapper.map(error).userMessage)),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(familyMembersProvider);
    final invites = ref.watch(pendingInvitesProvider);

    return Scaffold(
      backgroundColor: AppColors.abhibhavakBg,
      appBar: AppBar(
        title: const Text('Family'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _refresh(ref);
          await ref
              .read(familyMembersProvider.future)
              .catchError((_) => <FamilyMember>[]);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.screenHorizontalPadding,
            18,
            AppTheme.screenHorizontalPadding,
            AppTheme.screenBottomPadding + 12,
          ),
          children: [
            Text(
              'Family members can follow a trip only while you share that '
              'trip with them. You choose who, for each trip.',
              style: AppTheme.body,
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Invite a family member',
              variant: PrimaryButtonVariant.filledTeal,
              onPressed: () => _invite(context, ref),
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              label: 'I have an invite code',
              variant: PrimaryButtonVariant.outlinedNavy,
              onPressed: () => _accept(context, ref),
            ),
            const SizedBox(height: 22),
            ...switch (members) {
              AsyncData(:final value) => _memberSections(context, ref, value),
              AsyncError(:final error) => [
                ErrorStateView(
                  failure: ErrorMapper.map(error),
                  onRetry: () => _refresh(ref),
                ),
              ],
              _ => [const LoadingStateView(message: 'Loading family…')],
            },
            if (invites.value case final pending? when pending.isNotEmpty) ...[
              const SizedBox(height: 22),
              _SectionTitle('Invites not used yet'),
              for (final invite in pending) ...[
                _PendingInviteTile(
                  invite: invite,
                  onCancel: () => _revokeInvite(context, ref, invite),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _memberSections(
    BuildContext context,
    WidgetRef ref,
    List<FamilyMember> all,
  ) {
    final guardians = [
      for (final m in all)
        if (m.role == FamilyRole.guardian) m,
    ];
    final travellers = [
      for (final m in all)
        if (m.role == FamilyRole.traveller) m,
    ];
    Widget tile(FamilyMember m, int i) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PersonTile(
        name: m.name,
        photo: watchPhotoThumbnail(ref, m.photoPath),
        subtitle: m.subtitle,
        avatarColor: AvatarPalette.at(i),
        trailing: IconButton(
          tooltip: 'Remove ${m.name}',
          icon: const Icon(Icons.person_remove_outlined),
          color: AppColors.mutedText,
          onPressed: () => _remove(context, ref, m),
        ),
      ),
    );
    return [
      _SectionTitle('Can follow my shared trips'),
      if (guardians.isEmpty)
        Text(
          'Nobody yet. Invite a family member and give them the code.',
          style: AppTheme.body,
        ),
      for (var i = 0; i < guardians.length; i++) tile(guardians[i], i),
      const SizedBox(height: 22),
      _SectionTitle('I can follow'),
      if (travellers.isEmpty)
        Text(
          'Nobody yet. Ask the traveller for an invite code.',
          style: AppTheme.body,
        ),
      for (var i = 0; i < travellers.length; i++)
        tile(travellers[i], i + guardians.length),
    ];
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text.toUpperCase(), style: AppTheme.labelUppercase),
  );
}

class _PendingInviteTile extends StatelessWidget {
  const _PendingInviteTile({required this.invite, required this.onCancel});

  final PendingInvite invite;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(invite.label, style: AppTheme.bodyPrimary),
              Text(
                'Expires ${TripFormat.formatDateTime(invite.expiresAt)}',
                style: AppTheme.body,
              ),
            ],
          ),
        ),
        TextButton(onPressed: onCancel, child: const Text('Cancel invite')),
      ],
    ),
  );
}

class _CreateInviteDialog extends ConsumerStatefulWidget {
  const _CreateInviteDialog();

  @override
  ConsumerState<_CreateInviteDialog> createState() =>
      _CreateInviteDialogState();
}

class _CreateInviteDialogState extends ConsumerState<_CreateInviteDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _relation = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _relation.dispose();
    super.dispose();
  }

  static String? _required(String? value, String field) =>
      (value ?? '').trim().isEmpty ? '$field is required' : null;

  Future<void> _create() async {
    if (!(_formKey.currentState?.validate() ?? false) || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final invite = await ref
          .read(familyRepositoryProvider)
          .createInvite(
            label: _name.text.trim(),
            relation: _relation.text.trim(),
          );
      if (mounted) Navigator.of(context).pop(invite);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = ErrorMapper.map(error).userMessage;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Invite a family member'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _name,
            autofocus: true,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'Their name'),
            validator: (v) => _required(v, 'Name'),
          ),
          TextFormField(
            controller: _relation,
            maxLength: 40,
            decoration: const InputDecoration(
              labelText: 'Relation',
              hintText: 'Mother, brother, friend…',
            ),
            validator: (v) => _required(v, 'Relation'),
          ),
          FormErrorBanner(_error),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: _busy ? null : _create,
        child: Text(_busy ? 'Creating…' : 'Create code'),
      ),
    ],
  );
}

/// Shows a new code once (the server keeps only its hash).
class _InviteCodeDialog extends StatelessWidget {
  const _InviteCodeDialog({required this.invite});

  final CreatedInvite invite;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Invite code'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Give this code to your family member. They enter it in Yatra '
          'Bharosa under Family → "I have an invite code".',
          style: AppTheme.body,
        ),
        const SizedBox(height: 16),
        Center(
          child: SelectableText(
            invite.code,
            key: const Key('invite-code'),
            style: GoogleFonts.robotoMono(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
              letterSpacing: 2,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'It works once, until ${TripFormat.formatDateTime(invite.expiresAt)}. '
          'It is shown only now: share it with that person only.',
          style: AppTheme.body,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: invite.code));
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Code copied')));
          }
        },
        child: const Text('Copy code'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Done'),
      ),
    ],
  );
}

class _AcceptInviteDialog extends ConsumerStatefulWidget {
  const _AcceptInviteDialog();

  @override
  ConsumerState<_AcceptInviteDialog> createState() =>
      _AcceptInviteDialogState();
}

class _AcceptInviteDialogState extends ConsumerState<_AcceptInviteDialog> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _code.text.trim();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(familyRepositoryProvider)
          .acceptInvite(code);
      if (!mounted) return;
      if (result.status == InviteAcceptStatus.ok ||
          result.status == InviteAcceptStatus.exists) {
        Navigator.of(context).pop(result);
      } else {
        setState(() {
          _busy = false;
          _error = result.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = ErrorMapper.map(error).userMessage;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Enter invite code'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _code,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(hintText: 'XXXXX-XXXXX'),
          onSubmitted: (_) => _submit(),
        ),
        FormErrorBanner(_error),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: _busy ? null : _submit,
        child: Text(_busy ? 'Checking…' : 'Join'),
      ),
    ],
  );
}
