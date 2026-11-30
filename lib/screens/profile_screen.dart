import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets/chigzo_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../legal_content.dart';
import '../utils/external_links.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../models/models.dart';
import '../supabase_client.dart';
import '../widgets/legal_dialog.dart';
import '../widgets/notification_bell.dart';
import '../widgets/list_page_scaffold.dart';
import '../utils.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final authState = ref.watch(authProvider);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const ChigzoLogo(height: 22),
        actions: const [NotificationBell()],
      ),
      body: profile.when(
        data: (data) {
          final email = authState.session?.user.email ?? '';
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(profileProvider);
              await ref.read(profileProvider.future);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: CluvoTheme.primary.withValues(alpha: 0.15),
                    backgroundImage:
                        data != null &&
                            data.avatarUrl != null &&
                            data.avatarUrl!.isNotEmpty
                        ? NetworkImage(data.avatarUrl!)
                        : null,
                    child:
                        data == null ||
                            data.avatarUrl == null ||
                            data.avatarUrl!.isEmpty
                        ? Text(
                            email.isNotEmpty ? email[0].toUpperCase() : 'U',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: CluvoTheme.primary,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    data != null
                        ? '${data.firstName ?? ''} ${data.lastName ?? ''}'
                        : email,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    email,
                    style: TextStyle(
                      color: context.cluvoTextSecondary,
                      fontSize: 14,
                    ),
                  ),
                  if (data != null && data.username != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      '@${data.username}',
                      style: TextStyle(
                        color: context.cluvoTextSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/edit-profile'),
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text(
                        'Edit Profile',
                        style: TextStyle(fontSize: 14),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: CluvoTheme.primary,
                        side: BorderSide(color: CluvoTheme.primary),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.cluvoSurface,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 16,
                          color: context.cluvoTextSecondary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Joined ${data != null ? formatDate(data.createdAt.toIso8601String()) : ''}',
                          style: TextStyle(
                            color: context.cluvoTextSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (data?.deletionGraceStartedAt != null) ...[
                    _deletionBanner(context, ref, data!),
                    const SizedBox(height: 20),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Your Activity',
                      style: TextStyle(
                        fontFamily: 'PlayfairDisplay',
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: context.cluvoTextPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ActivityCard(
                    leading: _menuLeading(Icons.bookmark_outline),
                    title: 'Wishlist',
                    subtitle: 'Saved events & communities',
                    onTap: () => context.push('/profile/wishlist'),
                  ),
                  ActivityCard(
                    leading: _menuLeading(Icons.groups_outlined),
                    title: 'Communities',
                    subtitle: "Communities you've joined",
                    onTap: () => context.push('/profile/communities'),
                  ),
                  ActivityCard(
                    leading: _menuLeading(Icons.event_available_outlined),
                    title: 'Registrations',
                    subtitle: 'Events you\u2019re registered for',
                    onTap: () => context.push('/profile/registrations'),
                  ),
                  ActivityCard(
                    leading: _menuLeading(Icons.payments_outlined),
                    title: 'Payments',
                    subtitle: 'Your payment history',
                    onTap: () => context.push('/profile/payments'),
                  ),
                  ActivityCard(
                    leading: _menuLeading(Icons.privacy_tip_outlined),
                    title: 'Privacy Policy',
                    subtitle: 'How we collect and use your data',
                    onTap: () => showLegalDialog(
                      context,
                      title: 'Privacy Policy',
                      sections: privacyPolicySections,
                    ),
                  ),
                  ActivityCard(
                    leading: _menuLeading(Icons.description_outlined),
                    title: 'Terms of Service',
                    subtitle: 'Rules for using chigzo',
                    onTap: () => showLegalDialog(
                      context,
                      title: 'Terms of Service',
                      sections: termsSections,
                    ),
                  ),
                  ActivityCard(
                    leading: _menuLeading(Icons.mail_outline),
                    title: 'Contact Us',
                    subtitle: 'chigzo.app@gmail.com',
                    onTap: () async {
                      final opened = await openExternalLink(
                        'mailto:chigzo.app@gmail.com?subject=chigzo%20Support',
                        allowMailto: true,
                      );
                      if (!opened && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('No email app found on this device.'),
                          ),
                        );
                      }
                    },
                  ),
                  ActivityCard(
                    leading: _menuLeading(Icons.delete_outline),
                    title: 'Delete Account',
                    subtitle: 'Schedule deletion (30-day grace period)',
                    onTap: () => _confirmDeleteAccount(context, ref),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await ref.read(authProvider.notifier).signOut();
                        if (context.mounted) context.go('/login');
                      },
                      icon: const Icon(Icons.logout, size: 18),
                      label: const Text('Sign Out'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          );
        },
        loading: () => _buildSkeleton(context),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 40,
                  color: context.cluvoTextSecondary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Error: $e',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.cluvoTextSecondary),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(profileProvider),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Tap to Retry'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CluvoTheme.primary,
                    side: BorderSide(color: CluvoTheme.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => const _DeleteAccountDialog(),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final res = await supabase.functions.invoke(
        'delete-account',
        body: {
          'consent_accepted': true,
          'policy_version': deletionPolicyVersion,
          'source': 'mobile',
        },
      );
      if (res.data?['success'] == true) {
        await ref.read(authProvider.notifier).signOut();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Your account is scheduled for deletion in 30 days. '
              'Log back in any time to keep it.',
            ),
          ),
        );
        context.go('/login');
      } else {
        final msg =
            res.data?['error'] as String? ??
            'Could not schedule account deletion. Please try again.';
        if (context.mounted) _showErrorDialog(context, msg);
      }
    } catch (e) {
      final msg = e is FunctionException && e.details is Map
          ? ((e.details as Map)['error'] as String? ??
                'Could not schedule account deletion.')
          : 'Could not schedule account deletion. Check your connection and try again.';
      if (context.mounted) _showErrorDialog(context, msg);
    }
  }

  Widget _deletionBanner(BuildContext context, WidgetRef ref, Profile profile) {
    final due = profile.deletionDueAt;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.orange),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Account scheduled for deletion',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            due != null
                ? 'Your account will be permanently deleted on '
                      '${formatDate(due.toIso8601String())}. '
                      'Log in any time before then to cancel.'
                : 'Your account is scheduled for permanent deletion.',
            style: TextStyle(
              color: context.cluvoTextSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.orange),
              onPressed: () => _cancelAccountDeletion(context, ref),
              icon: const Icon(Icons.favorite_border, size: 16),
              label: const Text('Keep my account'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _cancelAccountDeletion(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await supabase.functions.invoke('cancel-account-deletion', body: {
        'source': 'mobile',
      });
      if (res.data?['success'] == true) {
        ref.invalidate(profileProvider);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Welcome back — your account is kept.')),
        );
      } else {
        final msg =
            res.data?['error'] as String? ??
            'Could not restore your account. Please contact support.';
        if (context.mounted) _showErrorDialog(context, msg);
      }
    } catch (e) {
      final msg = e is FunctionException && e.details is Map
          ? ((e.details as Map)['error'] as String? ??
                'Could not restore your account.')
          : 'Could not restore your account. Please try again.';
      if (context.mounted) _showErrorDialog(context, msg);
    }
  }

  void _showErrorDialog(BuildContext context, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Account not deleted'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Widget _menuLeading(IconData icon) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: CluvoTheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: CluvoTheme.primary, size: 22),
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 20),
        CircleAvatar(radius: 40, backgroundColor: context.cluvoChipFill),
        const SizedBox(height: 16),
        Center(
          child: Container(
            height: 16,
            width: 160,
            decoration: BoxDecoration(
              color: context.cluvoChipFill,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Container(
            height: 12,
            width: 200,
            decoration: BoxDecoration(
              color: context.cluvoChipFill,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Container(
          height: 48,
          decoration: BoxDecoration(
            color: context.cluvoChipFill,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        const SizedBox(height: 28),
        Container(
          height: 16,
          width: 120,
          decoration: BoxDecoration(
            color: context.cluvoChipFill,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 76,
          decoration: BoxDecoration(
            color: context.cluvoChipFill,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 76,
          decoration: BoxDecoration(
            color: context.cluvoChipFill,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 76,
          decoration: BoxDecoration(
            color: context.cluvoChipFill,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ],
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  bool _acknowledged = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Deletion terms · v$deletionPolicyVersion',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(deletionPolicyText, style: TextStyle(fontSize: 13)),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _acknowledged,
              onChanged: (v) => setState(() => _acknowledged = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'I understand the 30-day deletion terms',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: _acknowledged ? () => Navigator.pop(context, true) : null,
          child: const Text('Schedule deletion'),
        ),
      ],
    );
  }
}
