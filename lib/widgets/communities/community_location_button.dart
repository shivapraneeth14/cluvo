import 'package:flutter/material.dart';

import '../events/events_location_button.dart';

/// Communities' city chip. Identical control to Events so a single picker
/// (`/location`) drives every feed.
class CommunityLocationButton extends StatelessWidget {
  const CommunityLocationButton({super.key});

  @override
  Widget build(BuildContext context) => const EventsLocationButton();
}
