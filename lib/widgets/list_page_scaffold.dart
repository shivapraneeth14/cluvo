import 'package:flutter/material.dart';

import '../theme.dart';

/// Common layout for full-bleed list pages (My Communities / Registrations /
/// Payments / Wishlist): a cream page with a circular back control, a centred
/// page title and refreshable content constrained to a comfortable measure.
class ListPageScaffold extends StatelessWidget {
  final String title;
  final Future<void> Function()? onRefresh;
  final Widget child;

  /// Optional widget pinned to the bottom of the page (e.g. a summary bar).
  final Widget? bottom;

  /// `true` wraps [child] in a padded `ListView` (normal list pages). Set to
  /// `false` for pages whose child is itself a scrollable (e.g. a receipt
  /// `ListView`), otherwise two vertical viewports nest and the inner one gets
  /// unbounded height.
  final bool scrollable;

  const ListPageScaffold({
    super.key,
    required this.title,
    this.onRefresh,
    required this.child,
    this.bottom,
    this.scrollable = true,
  });

  @override
  Widget build(BuildContext context) {
    final body = scrollable
        ? ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [child],
          )
        : child;

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      bottomNavigationBar: bottom,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                SizedBox(
                  height: CluvoTheme.appBarHeight,
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Material(
                        color: CluvoTheme.white,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.of(context).maybePop(),
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.arrow_back,
                              size: 18,
                              color: CluvoTheme.ink,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CluvoTheme.body(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: CluvoTheme.ink,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 52),
                    ],
                  ),
                ),
                Expanded(
                  child: onRefresh != null
                      ? RefreshIndicator(
                          color: CluvoTheme.accent,
                          onRefresh: onRefresh!,
                          child: body,
                        )
                      : body,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Common floating row card used across list pages.
class ActivityCard extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const ActivityCard({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: CluvoTheme.ink,
                          height: 1.3,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CluvoTheme.body(
                            fontSize: 12.5,
                            color: CluvoTheme.muted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                if (onTap != null) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: CluvoTheme.muted,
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

/// Common empty-list placeholder with a tinted icon circle.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const EmptyState({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 20),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: CluvoTheme.lilac,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: CluvoTheme.accent),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: CluvoTheme.body(
                color: CluvoTheme.muted,
                fontSize: 13.5,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
