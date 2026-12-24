import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/wishlist_provider.dart';
import '../../supabase_client.dart';
import '../../theme.dart';
import 'app_icons.dart';

/// White circular heart that writes to the existing wishlist provider.
///
/// Shared by event and community cards so the save affordance looks identical
/// everywhere. Hidden for signed-out share-link views, matching the old
/// `WishlistButton` behaviour.
class AppHeartButton extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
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
      child: Material(
        color: background,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => ref.read(wishlistProvider.notifier).toggle(type, id),
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: SaveHeart(
                saved: saved,
                size: size * 0.5,
                color: saved ? CluvoTheme.accent : CluvoTheme.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
