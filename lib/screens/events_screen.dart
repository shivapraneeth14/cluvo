import 'package:flutter/material.dart';

import 'events_browse_screen.dart';

/// The Events tab.
///
/// The catalogue itself lives in [EventsBrowseScreen] so the tab and
/// `/events/all` stay identical; only the back affordance differs.
class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const EventsBrowseScreen(embedded: true);
}
