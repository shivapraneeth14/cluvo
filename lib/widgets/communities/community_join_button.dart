import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/models.dart';
import '../../providers/community_provider.dart';
import '../../supabase_client.dart';
import '../../theme.dart';

/// Join / leave control backed by real membership state. Shows meaningful
/// success and error feedback, never silently swallows failures, and refreshes
/// the confirmed membership + database-maintained member count afterwards.
class CommunityJoinButton extends ConsumerStatefulWidget {
  final Community community;
  final bool expanded;

  /// When true the button sits over a photographic card, so it switches to a
  /// white treatment that stays legible on the dark scrim and renders compact.
  final bool onImage;

  const CommunityJoinButton({
    super.key,
    required this.community,
    this.expanded = false,
    this.onImage = false,
  });

  @override
  ConsumerState<CommunityJoinButton> createState() =>
      _CommunityJoinButtonState();
}

class _CommunityJoinButtonState extends ConsumerState<CommunityJoinButton> {
  bool _busy = false;

  Future<void> _toggle(bool isMember) async {
    if (_busy) return;
    final session = supabase.auth.currentSession;
    if (session == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to join a community.')),
      );
      context.push('/login');
      return;
    }

    setState(() => _busy = true);
    final service = ref.read(communityMembershipProvider);
    try {
      if (isMember) {
        await service.leave(widget.community.id);
      } else {
        await service.join(widget.community.id);
      }
      if (!mounted) return;
      ref.invalidate(myMembershipsProvider);
      ref.read(communitiesProvider.notifier).refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMember
                ? 'Left ${widget.community.name}.'
                : 'Joined ${widget.community.name}!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMember
                ? 'Could not leave community. Please try again.'
                : 'Could not join community. Please try again.',
          ),
          backgroundColor: context.cluvoErrorText,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final memberships =
        ref.watch(myMembershipsProvider).valueOrNull ?? const [];
    final isMember = memberships.any(
      (m) => m.community.id == widget.community.id,
    );
    final onImage = widget.onImage;

    final (bg, fg) = onImage
        ? (CluvoTheme.white, CluvoTheme.ink)
        : isMember
        ? (CluvoTheme.mint, CluvoTheme.success)
        : (CluvoTheme.ink, CluvoTheme.white);

    final radius = BorderRadius.circular(CluvoTheme.radiusPill);
    final child = _busy
        ? SizedBox(
            width: 15,
            height: 15,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        : Text(
            isMember ? 'Joined' : 'Join',
            style: CluvoTheme.body(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.2,
            ),
          );

    return SizedBox(
      width: widget.expanded ? double.infinity : null,
      height: CluvoTheme.scaledMinHeight(context, onImage ? 32 : 34),
      child: Material(
        color: bg,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _busy ? null : () => _toggle(isMember),
          borderRadius: radius,
          hoverColor: Colors.black.withValues(alpha: 0.06),
          // widthFactor keeps the pill compact even when its parent offers a
          // bounded width (Wrap gives children maxWidth, where an aligned
          // Container would stretch edge-to-edge).
          child: Center(
            widthFactor: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
