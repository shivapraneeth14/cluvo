import 'package:flutter/material.dart';

/// Mood categories shown on Home. Queries are search keywords, not filters.
class Mood {
  final String label;
  final String subtitle;
  final String query;
  final IconData icon;
  final List<String> matchKeys;

  const Mood({
    required this.label,
    required this.subtitle,
    required this.query,
    required this.icon,
    required this.matchKeys,
  });
}

const List<Mood> kMoods = [
  Mood(
    label: 'Chill evenings',
    subtitle: 'Music & easy hangs',
    query: 'music',
    icon: Icons.nightlife_outlined,
    matchKeys: ['music', 'concert'],
  ),
  Mood(
    label: 'Learn something',
    subtitle: 'Talks, classes & workshops',
    query: 'workshop',
    icon: Icons.school_outlined,
    matchKeys: ['workshop', 'education', 'tech', 'learn', 'business'],
  ),
  Mood(
    label: 'Meet people',
    subtitle: 'Mixers & community nights',
    query: 'meetup',
    icon: Icons.groups_outlined,
    matchKeys: ['social', 'community', 'network', 'business'],
  ),
  Mood(
    label: 'Get active',
    subtitle: 'Sports, fitness & outdoors',
    query: 'sports',
    icon: Icons.directions_run,
    matchKeys: ['sport', 'fitness', 'health', 'outdoor'],
  ),
  Mood(
    label: 'Try something new',
    subtitle: 'Food, art & adventure',
    query: 'experience',
    icon: Icons.explore_outlined,
    matchKeys: ['food', 'art', 'culture', 'travel', 'game'],
  ),
];
