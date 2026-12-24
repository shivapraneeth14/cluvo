import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';

// Lifecycle status chip shown on event cards: status above the price.
// Compact by design (icon only for Live) so it fits small grid cards.
class EventStatusChip extends StatelessWidget {
  final EventLifecycle lifecycle;
  const EventStatusChip({super.key, required this.lifecycle});

  @override
  Widget build(BuildContext context) {
    switch (lifecycle) {
      case EventLifecycle.cancelled:
        return _chip(CluvoTheme.neutralStrong, 'Cancelled');
      case EventLifecycle.closed:
        return _chip(CluvoTheme.muted, 'Closed');
      case EventLifecycle.live:
        return _chip(CluvoTheme.error, 'Live', withIcon: true);
      case EventLifecycle.active:
        return _chip(CluvoTheme.success, 'Active');
    }
  }

  Widget _chip(Color bg, String label, {bool withIcon = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (withIcon) ...[
            const Icon(Icons.circle, size: 7, color: Colors.white),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}
