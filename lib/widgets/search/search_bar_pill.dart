import 'package:flutter/material.dart';
import '../../theme.dart';
import '../ui/app_icons.dart';

/// Shared Hero tag linking the Home search capsule to the Search screen's
/// field. Flutter's Hero supports flying across nested navigators as long as
/// the source route is a current `PageRoute`, so this works with the shell's
/// branch navigator even though `/search` is pushed on the root navigator.
const String kSearchHeroTag = 'cluvo-search-bar';

const String kSearchHint = 'Search events, communities, venues…';

/// A white, pill-shaped search surface used both as the Home capsule and as
/// the Search screen's header field so the Hero morph is seamless.
class SearchBarPill extends StatelessWidget {
  final Widget child;
  final Widget? trailing;
  final double height;
  final double leadingPadding;

  const SearchBarPill({
    super.key,
    required this.child,
    this.trailing,
    this.height = 52,
    this.leadingPadding = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: Row(
        children: [
          SizedBox(width: leadingPadding),
          const Icon(AppIcons.search, size: 20, color: CluvoTheme.muted),
          const SizedBox(width: 10),
          Expanded(child: child),
          if (trailing != null) trailing! else SizedBox(width: leadingPadding),
        ],
      ),
    );
  }
}

/// Shuttle rendered mid-flight by both [Hero]s. It intentionally matches the
/// Search screen's empty field (plain white pill + hint) so nothing "pops"
/// when the real text field settles.
Widget searchPillShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection flightDirection,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  return Material(
    type: MaterialType.transparency,
    child: Container(
      decoration: BoxDecoration(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
      ),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: const Row(
        children: [
          Icon(AppIcons.search, size: 20, color: CluvoTheme.muted),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              kSearchHint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: CluvoTheme.bodyFamily,
                color: CluvoTheme.muted,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
