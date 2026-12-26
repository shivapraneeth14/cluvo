import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/wishlist_provider.dart';
import '../../supabase_client.dart';
import '../../theme.dart';
import 'app_icons.dart';
import 'motion.dart';

/// White circular heart that writes to the existing wishlist provider.
///
/// Shared by event and community cards so the save affordance looks identical
/// everywhere. Hidden for signed-out share-link views, matching the old
/// `WishlistButton` behaviour.
class AppHeartButton extends ConsumerStatefulWidget {
  const AppHeartButton({
    super.key,
    required this.type,
    required this.id,
    this.size = 32,
    this.background = CluvoTheme.white,
  });

  final String type;
  final String id;
  final double size;
  final Color background;

  @override
  ConsumerState<AppHeartButton> createState() => _AppHeartButtonState();
}

class _AppHeartButtonState extends ConsumerState<AppHeartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1,
    );
  }

  /// Fills, grows once, and settles.
  late final Animation<double> _scale = _pop.drive(
    TweenSequence([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.7,
          end: 1.18,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 60,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.18,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 40,
      ),
    ]),
  );

  void _toggle(bool saved) {
    ref.read(wishlistProvider.notifier).toggle(widget.type, widget.id);
    if (saved) return;
    HapticFeedback.lightImpact();
    if (!Motion.reduced(context)) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final id = widget.id;
    final size = widget.size;
    if (supabase.auth.currentSession == null) {
      return const SizedBox.shrink();
    }

    final state = ref.watch(wishlistProvider);
    final saved = type == wishlistEvent
        ? state.savedEvents.containsKey(id)
        : state.savedCommunities.containsKey(id);

    return Semantics(
      label: saved ? 'Remove from saved' : 'Save',
      button: true,
      child: PressScale(
        child: Material(
          color: widget.background,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _toggle(saved),
            child: SizedBox(
              width: size,
              height: size,
              child: Center(
                child: ScaleTransition(
                  scale: _scale,
                  child: SaveHeart(
                    saved: saved,
                    size: size * 0.5,
                    color: saved ? CluvoTheme.accent : CluvoTheme.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
