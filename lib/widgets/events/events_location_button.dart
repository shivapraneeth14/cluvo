import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/location_provider.dart';
import '../../theme.dart';

/// Compact city chip. The city only *prioritises* the feed (matching items
/// first) — it never hides anything. Tapping opens the full picker at
/// `/location` so Home, Events and Communities share one control.
class EventsLocationButton extends ConsumerWidget {
  const EventsLocationButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(locationControllerProvider);
    final label = state.status == LocationStatus.detecting && !state.hasCity
        ? 'Locating…'
        : (state.hasCity ? state.city! : 'Any location');

    return Material(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/location'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_on_rounded,
                size: 15,
                color: CluvoTheme.accent,
              ),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CluvoTheme.body(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: CluvoTheme.ink,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 17,
                color: CluvoTheme.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
