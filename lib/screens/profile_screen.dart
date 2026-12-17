import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../legal_content.dart';
import '../models/models.dart';
import '../providers/activity_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/community_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/wishlist_provider.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../utils/external_links.dart';
import '../widgets/deletion_banner.dart';
import '../widgets/notification_bell.dart';
import '../widgets/ui/app_empty_state.dart';
import '../widgets/ui/app_skeleton.dart';

/// Profile tab (p35 + p36): identity, counters, joined communities, shortcuts
/// into tickets and wishlist, and the full Account & settings section inline.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(wishlistProvider.notifier).load();
      }
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(profileProvider);
    ref.invalidate(myMembershipsProvider);
    ref.invalidate(myRegistrationsProvider);
    ref.invalidate(wishlistProvider);
    ref.invalidate(unreadCountProvider);
    await Future.wait([
      ref.read(profileProvider.future).catchError((_) => null),
      ref.read(wishlistProvider.notifier).load(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final authState = ref.watch(authProvider);
    final isDesktop = MediaQuery.sizeOf(context).width >= 1024;

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: profile.when(
          data: (data) {
            final email = authState.session?.user.email ?? '';
            return RefreshIndicator(
              color: CluvoTheme.accent,
              onRefresh: _refresh,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                    children: [
                      _header(isDesktop),
                      const SizedBox(height: 22),
                      _identity(data, email),
                      const SizedBox(height: 18),
                      _editButton(),
                      if (data != null &&
                          data.deletionGraceStartedAt != null) ...[
                        const SizedBox(height: 16),
                        DeletionBanner(profile: data),
                      ],
                      const SizedBox(height: 18),
                      _stats(),
                      ..._yourCommunitiesSection(),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: _ShortcutCard(
                              icon: Icons.confirmation_number_outlined,
                              title: 'Your tickets',
                              subtitle: _upcomingLabel(),
                              onTap: () =>
                                  context.push('/profile/registrations'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ShortcutCard(
                              icon: Icons.favorite_rounded,
                              title: 'Wishlist',
                              subtitle: _savedLabel(),
                              onTap: () => context.push('/profile/wishlist'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Account & settings',
                        style: CluvoTheme.heading(
                          context: context,
                          fontSize: 20,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _settingsCard(),
                      const SizedBox(height: 16),
                      Text(
                        'Your data stays with Chigzo. Deleting your account '
                        'starts a 30-day grace period.',
                        style: CluvoTheme.body(
                          fontSize: 13,
                          color: CluvoTheme.muted,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _supportLink(),
                    ],
                  ),
                ),
              ),
            );
          },
          loading: () => const _ProfileSkeleton(),
          error: (e, _) => Center(
            child: AppEmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load your profile',
              body: 'Check your connection and try again.',
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(profileProvider),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(bool isDesktop) {
    return Row(
      children: [
        Text(
          'Profile',
          style: CluvoTheme.heading(
            context: context,
            fontSize: isDesktop ? 36 : 30,
            height: 1.1,
            letterSpacing: -0.9,
          ),
        ),
        const Spacer(),
        Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            color: CluvoTheme.white,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const NotificationBell(),
        ),
      ],
    );
  }

  Widget _identity(Profile? data, String email) {
    final first = data?.firstName?.trim() ?? '';
    final last = data?.lastName?.trim() ?? '';
    final fullName = '$first $last'.trim();
    final displayName = fullName.isNotEmpty
        ? fullName
        : (data?.username?.trim().isNotEmpty == true
              ? data!.username!.trim()
              : email);
    final avatarUrl = data?.avatarUrl;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;
    final initials = _initials(fullName, email);
    final username = data?.username?.trim();

    return Row(
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: const BoxDecoration(
            color: CluvoTheme.lilac,
            shape: BoxShape.circle,
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: hasAvatar
              ? CachedNetworkImage(
                  imageUrl: avatarUrl,
                  fit: BoxFit.cover,
                  width: 84,
                  height: 84,
                  errorWidget: (_, _, _) => Text(
                    initials,
                    style: CluvoTheme.heading(
                      context: context,
                      fontSize: 26,
                      color: CluvoTheme.plum,
                      letterSpacing: 0.4,
                    ),
                  ),
                )
              : Text(
                  initials,
                  style: CluvoTheme.heading(
                    context: context,
                    fontSize: 26,
                    color: CluvoTheme.plum,
                    letterSpacing: 0.4,
                  ),
                ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: CluvoTheme.heading(
                  context: context,
                  fontSize: 22,
                  height: 1.15,
                  letterSpacing: -0.4,
                ),
              ),
              if (email.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CluvoTheme.body(
                    fontSize: 13,
                    color: CluvoTheme.muted,
                    height: 1.35,
                  ),
                ),
              ],
              if (username != null && username.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  '@$username',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CluvoTheme.body(
                    fontSize: 13,
                    color: CluvoTheme.muted,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _initials(String name, String email) {
    final source = name.trim().isNotEmpty ? name.trim() : email.trim();
    if (source.isEmpty) return 'U';
    final parts = source.split(RegExp(r'[\s._-]+')).where((p) => p.isNotEmpty);
    final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return letters.isEmpty ? 'U' : letters;
  }

  Widget _editButton() {
    return Material(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/edit-profile'),
        child: SizedBox(
          height: CluvoTheme.scaledMinHeight(context, 50),
          child: const Center(
            child: Text(
              'Edit profile',
              style: TextStyle(
                fontFamily: CluvoTheme.bodyFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: CluvoTheme.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stats() {
    final savedCount = ref.watch(wishlistProvider).savedEvents.length;
    final joinedCount =
        ref.watch(myMembershipsProvider).valueOrNull?.length ?? 0;
    return Container(
      decoration: BoxDecoration(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      ),
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(child: _statColumn('$savedCount', 'Saved events')),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: CluvoTheme.line,
            ),
            Expanded(child: _statColumn('$joinedCount', 'Joined communities')),
          ],
        ),
      ),
    );
  }

  Widget _statColumn(String count, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          count,
          style: CluvoTheme.heading(context: context, fontSize: 24, letterSpacing: -0.5),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: CluvoTheme.body(
            fontSize: 12.5,
            color: CluvoTheme.muted,
            height: 1.3,
          ),
        ),
      ],
    );
  }

  /// "Your communities" is only shown when the user has actually joined at
  /// least one community — no heading, skeleton, error or empty prompt.
  List<Widget> _yourCommunitiesSection() {
    final memberships =
        ref.watch(myMembershipsProvider).valueOrNull ?? const [];
    if (memberships.isEmpty) return const [];
    return [
      const SizedBox(height: 26),
      Text(
        'Your communities',
        style: CluvoTheme.heading(context: context, fontSize: 20, letterSpacing: -0.4),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 142,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: memberships.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, i) =>
              _CommunityTile(community: memberships[i].community),
        ),
      ),
    ];
  }

  String _upcomingLabel() {
    final regs = ref.watch(myRegistrationsProvider).valueOrNull ?? const [];
    final now = DateTime.now();
    var count = 0;
    for (final r in regs) {
      if (r['status'] != 'confirmed') continue;
      final event = r['events'] as Map<String, dynamic>?;
      final start = DateTime.tryParse(
        (event?['start_date'] as String?) ?? '',
      )?.toLocal();
      if (start != null && start.isAfter(now)) count++;
    }
    return '$count upcoming';
  }

  String _savedLabel() {
    final state = ref.watch(wishlistProvider);
    final count = state.savedEvents.length + state.savedCommunities.length;
    return '$count saved';
  }

  Widget _settingsCard() {
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      ),
      child: Column(
        children: [
          _SettingsRow(
            icon: Icons.notifications_outlined,
            title: 'Notifications',
            trailing: unread > 0
                ? Text(
                    '$unread new',
                    style: CluvoTheme.body(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: CluvoTheme.accent,
                      height: 1.3,
                    ),
                  )
                : null,
            onTap: () => context.push('/notifications'),
          ),
          const _RowDivider(),
          _SettingsRow(
            icon: Icons.credit_card_outlined,
            title: 'Payment history',
            onTap: () => context.push('/profile/payments'),
          ),
          const _RowDivider(),
          _SettingsRow(
            icon: Icons.description_outlined,
            title: 'Terms and conditions',
            onTap: () => context.push('/legal/terms'),
          ),
          const _RowDivider(),
          _SettingsRow(
            icon: Icons.lock_outline_rounded,
            title: 'Privacy policy',
            onTap: () => context.push('/legal/privacy'),
          ),
          const _RowDivider(),
          _SettingsRow(
            icon: Icons.logout_rounded,
            title: 'Sign out',
            onTap: () async {
              await ref.read(authProvider.notifier).signOut();
              if (mounted) context.go('/login');
            },
          ),
          const _RowDivider(),
          _SettingsRow(
            icon: Icons.delete_outline,
            title: 'Delete account',
            danger: true,
            onTap: () => _confirmDeleteAccount(context, ref),
          ),
        ],
      ),
    );
  }

  Widget _supportLink() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        final opened = await openExternalLink(
          'mailto:chigzo.app@gmail.com?subject=chigzo%20Support',
          allowMailto: true,
        );
        if (!opened && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No email app found on this device.')),
          );
        }
      },
      child: Text(
        'Questions? chigzo.app@gmail.com',
        style: CluvoTheme.body(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: CluvoTheme.accent,
          height: 1.4,
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CluvoTheme.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => const _DeleteAccountSheet(),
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
          : 'Could not schedule account deletion. Check your connection and '
                'try again.';
      if (context.mounted) _showErrorDialog(context, msg);
    }
  }

  void _showErrorDialog(BuildContext context, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CluvoTheme.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Account not deleted',
          style: CluvoTheme.heading(context: context, fontSize: 18),
        ),
        content: Text(
          message,
          style: CluvoTheme.body(fontSize: 13.5, color: CluvoTheme.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(foregroundColor: CluvoTheme.accent),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _CommunityTile extends StatelessWidget {
  const _CommunityTile({required this.community});

  final Community community;

  @override
  Widget build(BuildContext context) {
    final banner = community.bannerUrl;
    final avatar = community.communityAvatarUrl;
    final url = (banner != null && banner.isNotEmpty)
        ? banner
        : ((avatar != null && avatar.isNotEmpty) ? avatar : null);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push('/communities/${community.id}'),
      child: SizedBox(
        width: 112,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
              child: SizedBox(
                width: 112,
                height: 104,
                child: url != null
                    ? CachedNetworkImage(
                        imageUrl: url,
                        fit: BoxFit.cover,
                        placeholder: (_, _) =>
                            const ColoredBox(color: CluvoTheme.lilac),
                        errorWidget: (_, _, _) => _fallback(context),
                      )
                    : _fallback(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              community.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CluvoTheme.body(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: CluvoTheme.ink,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallback(BuildContext context) {
    return ColoredBox(
      color: CluvoTheme.lilac,
      child: Center(
        child: Text(
          community.name.isNotEmpty ? community.name[0].toUpperCase() : 'C',
          style: CluvoTheme.heading(
            context: context,
            fontSize: 24,
            color: CluvoTheme.plum,
          ),
        ),
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 22, color: CluvoTheme.ink),
              const SizedBox(height: 12),
              Text(
                title,
                style: CluvoTheme.body(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: CluvoTheme.ink,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: CluvoTheme.body(
                  fontSize: 12.5,
                  color: CluvoTheme.muted,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: const [
        AppSkeleton(width: 140, height: 32, radius: 10),
        SizedBox(height: 24),
        Row(
          children: [
            AppSkeleton(width: 84, height: 84, radius: 42),
            SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton(width: 150, height: 20, radius: 6),
                SizedBox(height: 8),
                AppSkeleton(width: 190, height: 12, radius: 6),
              ],
            ),
          ],
        ),
        SizedBox(height: 18),
        AppSkeleton(width: double.infinity, height: 50, radius: 25),
        SizedBox(height: 18),
        AppSkeleton(width: double.infinity, height: 88, radius: 18),
        SizedBox(height: 24),
        AppSkeleton(width: 160, height: 20, radius: 6),
        SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: AppSkeleton(height: 112, radius: 18)),
            SizedBox(width: 10),
            Expanded(child: AppSkeleton(height: 112, radius: 18)),
            SizedBox(width: 10),
            Expanded(child: AppSkeleton(height: 112, radius: 18)),
          ],
        ),
      ],
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 18),
      child: Divider(height: 1, thickness: 1, color: Color(0xFFF1EDE6)),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.trailing,
    this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final fg = danger ? CluvoTheme.error : CluvoTheme.ink;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: danger ? CluvoTheme.error : CluvoTheme.plum,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: CluvoTheme.body(
                    fontSize: 15,
                    fontWeight: danger ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                    height: 1.3,
                  ),
                ),
              ),
              if (trailing != null) ...[trailing!, const SizedBox(width: 8)],
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: danger ? CluvoTheme.error : CluvoTheme.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Delete-account bottom sheet (p39): explains the grace period, requires an
/// explicit tick, then confirms. Pops `true` when deletion should proceed.
class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet();

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  bool _acknowledged = false;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            16 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6DED4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Delete account',
                style: CluvoTheme.heading(
                  context: context,
                  fontSize: 28,
                  height: 1.1,
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "Deleting your account starts a 30-day grace period. "
                "You'll be signed out now.",
                style: CluvoTheme.body(
                  fontSize: 14.5,
                  color: CluvoTheme.ink,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final bullet in const [
                        'You can cancel the deletion by signing back in within 30 days.',
                        'After 30 days, your personal data is permanently removed.',
                        'Some records are kept where the law or financial rules require it, such as payment and booking records.',
                        'Communities you own may need ownership handed over before deletion.',
                        "Deleting your account doesn't cancel or refund upcoming bookings.",
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 8, right: 10),
                                child: SizedBox(
                                  width: 4,
                                  height: 4,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: CluvoTheme.ink,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  bullet,
                                  style: CluvoTheme.body(
                                    fontSize: 14,
                                    color: CluvoTheme.ink,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        'Deletion policy version v$deletionPolicyVersion',
                        style: CluvoTheme.body(
                          fontSize: 12.5,
                          color: CluvoTheme.muted,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        deletionPolicyText,
                        style: CluvoTheme.body(
                          fontSize: 12.5,
                          color: CluvoTheme.muted,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Questions? chigzo.app@gmail.com',
                        style: CluvoTheme.body(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: CluvoTheme.accent,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        value: _acknowledged,
                        onChanged: (v) =>
                            setState(() => _acknowledged = v ?? false),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: CluvoTheme.ink,
                        checkColor: CluvoTheme.white,
                        side: const BorderSide(
                          color: Color(0xFFDDD5C8),
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        title: Text(
                          'I understand the 30-day deletion terms.',
                          style: CluvoTheme.body(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: CluvoTheme.ink,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 52),
                            backgroundColor: CluvoTheme.error,
                            foregroundColor: CluvoTheme.white,
                            disabledBackgroundColor: const Color(0xFFE9E1D5),
                            disabledForegroundColor: CluvoTheme.muted,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                CluvoTheme.radiusPill,
                              ),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: CluvoTheme.bodyFamily,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: _acknowledged
                              ? () => Navigator.pop(context, true)
                              : null,
                          child: const Text('Yes, delete my account'),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Center(
                        child: TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          style: TextButton.styleFrom(
                            foregroundColor: CluvoTheme.ink,
                            minimumSize: const Size(0, 44),
                            textStyle: const TextStyle(
                              fontFamily: CluvoTheme.bodyFamily,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Keep account'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
