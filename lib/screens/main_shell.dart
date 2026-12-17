import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/profile_provider.dart';
import '../models/models.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_card.dart';

class MainShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  static const double _desktopBreakpoint = 1024;

  bool _gracePromptShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybePromptGrace());
  }

  /// If the signed-in account is in its 30-day deletion grace period, show a
  /// one-time blocking prompt right after login. User must choose: keep
  /// account or delete anyway. If they choose delete anyway, they are signed
  /// out and cannot use the app; deletion continues.
  Future<void> _maybePromptGrace() async {
    if (_gracePromptShown || !mounted) return;
    _gracePromptShown = true;
    try {
      final profile = await ref.read(profileProvider.future);
      if (profile == null || !profile.deletionPending || !mounted) return;
      final keep = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => _DeletionGraceDialog(profile: profile),
      );
      if (keep == true) {
        await _keepAccount();
        return;
      }
      // Delete anyway - do not cancel, sign out and block entry.
      try {
        await supabase.auth.signOut();
      } catch (_) {}
      if (!mounted) return;
      context.go('/login');
    } catch (_) {
      // Profile may still be loading — fallback remains.
    }
  }

  Future<void> _keepAccount() async {
    try {
      final res = await supabase.functions.invoke(
        'cancel-account-deletion',
        body: {'source': 'mobile'},
      );
      if (res.data?['success'] == true) {
        ref.invalidate(profileProvider);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Welcome back — your account is kept.'),
          ),
        );
      }
    } catch (e) {
      final msg = e is FunctionException && e.details is Map
          ? ((e.details as Map)['error'] as String? ??
                'Could not restore your account.')
          : 'Could not restore your account. Please try again.';
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  void _go(int index) => widget.navigationShell.goBranch(index);

  @override
  Widget build(BuildContext context) {
    final isDesktop =
        MediaQuery.sizeOf(context).width >= _desktopBreakpoint;
    final index = widget.navigationShell.currentIndex;

    if (isDesktop) {
      return Scaffold(
        backgroundColor: CluvoTheme.paper,
        body: Column(
          children: [
            _DesktopNavBar(selectedIndex: index, onSelect: _go),
            Expanded(child: widget.navigationShell),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: widget.navigationShell,
      bottomNavigationBar: _BottomNavBar(
        selectedIndex: index,
        onSelect: _go,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Navigation
// ---------------------------------------------------------------------------

class _NavItem {
  const _NavItem(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

// Design order: Home · Events · Communities · Dine · Profile.
// The branch order in app.dart matches these indices.
const _navItems = <_NavItem>[
  _NavItem(Icons.home_outlined, Icons.home_rounded, 'Home'),
  _NavItem(Icons.calendar_today_outlined, Icons.calendar_today, 'Events'),
  _NavItem(Icons.people_outline, Icons.people, 'Communities'),
  _NavItem(Icons.restaurant_outlined, Icons.restaurant, 'Dine'),
  _NavItem(Icons.person_outline, Icons.person, 'Profile'),
];

class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({required this.selectedIndex, required this.onSelect});

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: CluvoTheme.white,
        border: Border(top: BorderSide(color: CluvoTheme.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: CluvoTheme.scaledMinHeight(context, 62),
          child: Row(
            children: [
              for (var i = 0; i < _navItems.length; i++)
                Expanded(
                  child: _BottomNavItem(
                    item: _navItems[i],
                    selected: i == selectedIndex,
                    onTap: () => onSelect(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? CluvoTheme.accent : CluvoTheme.muted;
    return InkWell(
      onTap: onTap,
      hoverColor: Colors.black.withValues(alpha: 0.03),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: 46,
            height: 28,
            decoration: BoxDecoration(
              color: selected ? CluvoTheme.accentTint : Colors.transparent,
              borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
            ),
            child: Icon(
              selected ? item.selectedIcon : item.icon,
              size: 20,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          // Shrink-to-fit instead of truncating: on narrow phones (or large
          // text) "Communities" would otherwise become "Commu...".
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                maxLines: 1,
                style: CluvoTheme.body(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopNavBar extends StatelessWidget {
  const _DesktopNavBar({required this.selectedIndex, required this.onSelect});

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: CluvoTheme.paper,
        border: Border(bottom: BorderSide(color: CluvoTheme.line)),
      ),
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Row(
            children: [
              const ChigzoWordmark(fontSize: 22),
              const Spacer(),
              for (var i = 0; i < _navItems.length; i++)
                _DesktopNavLink(
                  label: _navItems[i].label,
                  selected: i == selectedIndex,
                  onTap: () => onSelect(i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopNavLink extends StatelessWidget {
  const _DesktopNavLink({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 64,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? CluvoTheme.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: CluvoTheme.body(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? CluvoTheme.ink : CluvoTheme.muted,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Account-scheduled-for-deletion overlay (design p04)
// ---------------------------------------------------------------------------

class _DeletionGraceDialog extends StatelessWidget {
  const _DeletionGraceDialog({required this.profile});

  final Profile profile;

  String get _dueLabel {
    final date = profile.deletionDueAt;
    if (date == null) return '—';
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: CluvoTheme.paper,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: const BoxDecoration(
                        color: CluvoTheme.accentTint,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.schedule_rounded,
                        size: 38,
                        color: CluvoTheme.accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Your account is scheduled for deletion',
                    textAlign: TextAlign.center,
                    style: CluvoTheme.heading(
                      context: context,
                      fontSize: 24,
                      height: 1.2,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'You signed back in within the 30-day grace period. Keep '
                    'your account to cancel the deletion, or continue and '
                    'delete it now.',
                    textAlign: TextAlign.center,
                    style: CluvoTheme.body(
                      fontSize: 13,
                      color: CluvoTheme.muted,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SCHEDULED DELETION DATE',
                          style: CluvoTheme.caption(),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _dueLabel,
                          style: CluvoTheme.body(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: CluvoTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Divider(color: CluvoTheme.line, height: 1),
                        const SizedBox(height: 14),
                        Text(
                          'Deleting your account does not cancel or refund '
                          'bookings you have already paid for.',
                          style: CluvoTheme.body(
                            fontSize: 12,
                            color: CluvoTheme.muted,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  AppButton(
                    label: 'Cancel deletion',
                    onPressed: () => Navigator.pop(context, true),
                  ),
                  const SizedBox(height: 10),
                  AppButton(
                    label: 'Sign out',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => Navigator.pop(context, false),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Personal data is removed when the grace period ends.',
                    textAlign: TextAlign.center,
                    style: CluvoTheme.body(
                      fontSize: 11,
                      color: CluvoTheme.muted,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
