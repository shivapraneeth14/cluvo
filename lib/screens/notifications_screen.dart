import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../providers/notification_provider.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../widgets/ui/app_empty_state.dart';
import '../widgets/ui/app_skeleton.dart';
import '../widgets/ui/page_header.dart';

/// Where a notification leads, or null when there is nothing to open.
String? notificationRoute(Map<String, dynamic>? payload) {
  if (payload == null) return null;
  final id = payload['id'];
  if (payload['type'] == 'community' && id is String) return '/communities/$id';
  final event = payload['event_id'] ?? (payload['type'] == 'event' ? id : null);
  return event is String ? '/events/$event' : null;
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadCountProvider);
    await ref.read(notificationsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final notifications = ref.watch(notificationsProvider);

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                const _NotificationsTopBar(),
                Expanded(
                  child: notifications.when(
                    data: (data) => _buildList(data),
                    loading: () => const _NotificationsSkeleton(),
                    error: (e, _) => RefreshIndicator(
                      color: CluvoTheme.accent,
                      onRefresh: _refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          AppEmptyState(
                            icon: Icons.cloud_off_rounded,
                            title: 'Could not load notifications',
                            body: e.toString(),
                            actionLabel: 'Retry',
                            onAction: () => ref.invalidate(notificationsProvider),
                          ),
                        ],
                      ),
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

  Widget _buildList(List<AppNotification> data) {
    final unreadCount = data.where((n) => !n.read).length;
    final unread = data.where((n) => !n.read).toList();
    final summary = data.isEmpty
        ? '0 notifications'
        : unreadCount == 0
        ? '${data.length} notifications'
        : '${data.length} notifications · $unreadCount unread';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                summary,
                style: CluvoTheme.body(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: CluvoTheme.muted,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
              _filterTrack(),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Two swipeable pages: All (index 0) and Unread (index 1).
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildPage(data, unreadOnly: false),
              _buildPage(unread, unreadOnly: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPage(
    List<AppNotification> visible, {
    required bool unreadOnly,
  }) {
    return RefreshIndicator(
      color: CluvoTheme.accent,
      onRefresh: _refresh,
      child: visible.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                AppEmptyState(
                  icon: unreadOnly
                      ? Icons.mark_email_read_outlined
                      : Icons.notifications_none_rounded,
                  iconColor: CluvoTheme.accent,
                  title: unreadOnly
                      ? 'You’re all caught up'
                      : 'No notifications yet',
                  body: unreadOnly
                      ? 'Nothing unread right now.'
                      : 'Booking updates, event reminders and community '
                            'news will appear here.',
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                for (final n in visible)
                  _NotificationCard(
                    notification: n,
                    timeLabel: _timeLabel(n),
                    icon: _iconForType(n.type),
                    onTap: () => _open(n),
                  ),
              ],
            ),
    );
  }

  Widget _filterTrack() {
    const labels = ['All', 'Unread'];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEFEAE2),
        borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
      ),
      // Explicit inner height so the active white pill fills the segment.
      child: SizedBox(
        height: CluvoTheme.scaledMinHeight(context, 40),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final segWidth = constraints.maxWidth / labels.length;
            return AnimatedBuilder(
              animation: _tabController.animation ?? _tabController,
              builder: (context, _) {
                final value =
                    _tabController.animation?.value ??
                    _tabController.index.toDouble();
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    // White pill slides with taps and with the swipe gesture.
                    Positioned(
                      left: value * segWidth,
                      top: 0,
                      bottom: 0,
                      width: segWidth,
                      child: Container(
                        decoration: BoxDecoration(
                          color: CluvoTheme.white,
                          borderRadius: BorderRadius.circular(
                            CluvoTheme.radiusPill,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < labels.length; i++)
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _tabController.animateTo(i),
                              child: Center(
                                child: Text(
                                  labels[i],
                                  style: CluvoTheme.body(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: (value - i).abs() < 0.5
                                        ? CluvoTheme.ink
                                        : CluvoTheme.muted,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  (IconData, Color) _iconForType(String type) {
    switch (type) {
      case 'new_event':
        return (Icons.confirmation_number_rounded, CluvoTheme.accent);
      case 'new_media':
        return (Icons.photo_library_rounded, CluvoTheme.accent);
      case 'registration_confirmed':
        return (Icons.confirmation_number_rounded, CluvoTheme.accent);
      case 'event_cancelled':
        return (Icons.close_rounded, CluvoTheme.muted);
      case 'event_updated':
        return (Icons.access_time_filled_rounded, CluvoTheme.muted);
      case 'refund_initiated':
      case 'refund_completed':
        return (Icons.credit_card_rounded, CluvoTheme.accent);
      case 'removed_from_community':
        return (Icons.person_remove_rounded, CluvoTheme.muted);
      default:
        return (Icons.groups_rounded, CluvoTheme.muted);
    }
  }

  void _open(AppNotification n) {
    _markRead(n);
    final route = notificationRoute(n.payload);
    if (route != null) context.push(route);
  }

  Future<void> _markRead(AppNotification n) async {
    if (n.read) return;
    try {
      await supabase
          .from('notifications')
          .update({'read': true})
          .eq('id', n.id);
      if (!mounted) return;
      ref.invalidate(unreadCountProvider);
      ref.invalidate(notificationsProvider);
    } catch (_) {}
  }

  String _timeLabel(AppNotification notification) {
    final dt = notification.createdAt.toLocal();
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24 && now.day == dt.day) {
      return '${diff.inHours}h ago';
    }
    final yesterday = DateTime(now.year, now.month, now.day).subtract(
      const Duration(days: 1),
    );
    if (dt.year == yesterday.year &&
        dt.month == yesterday.month &&
        dt.day == yesterday.day) {
      return 'Yesterday';
    }
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]}';
  }
}

class _NotificationsTopBar extends StatelessWidget {
  const _NotificationsTopBar();

  @override
  Widget build(BuildContext context) {
    return PageHeader(
      title: 'Notifications',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/profile');
        }
      },
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.notification,
    required this.timeLabel,
    required this.icon,
    required this.onTap,
  });

  final AppNotification notification;
  final String timeLabel;
  final (IconData, Color) icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = !notification.read;
    final (iconData, iconColor) = icon;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: unread ? CluvoTheme.accentTint : CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: unread
                        ? CluvoTheme.accent.withValues(alpha: 0.16)
                        : const Color(0xFFF1EDE6),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(iconData, size: 20, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: CluvoTheme.body(
                                fontSize: 14.5,
                                fontWeight: unread
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: CluvoTheme.ink,
                                height: 1.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            timeLabel,
                            style: CluvoTheme.body(
                              fontSize: 11.5,
                              color: CluvoTheme.muted,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                      if ((notification.body ?? '').isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          notification.body!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: CluvoTheme.body(
                            fontSize: 12.5,
                            color: CluvoTheme.muted,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (unread) ...[
                  const SizedBox(width: 8),
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: SizedBox(
                      width: 8,
                      height: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: CluvoTheme.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationsSkeleton extends StatelessWidget {
  const _NotificationsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const AppSkeleton(width: 180, height: 14, radius: 6),
        const SizedBox(height: 14),
        const AppSkeleton(width: double.infinity, height: 48, radius: 999),
        const SizedBox(height: 14),
        for (var i = 0; i < 5; i++) ...[
          const AppSkeleton(
            width: double.infinity,
            height: 84,
            radius: CluvoTheme.radiusCard,
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
