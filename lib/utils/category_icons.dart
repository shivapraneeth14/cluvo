import 'package:flutter/material.dart';
import '../widgets/ui/app_icons.dart';

/// Shared, unified category vocabulary for the mobile app.
///
/// Organizers pick community and event categories from fixed preset lists in
/// the web portals, but the values are stored as free text. Both lists overlap
/// (e.g. "Music" / "Music & Arts", "Wellness" / "Health & Wellness"), so this
/// helper normalises them to a single icon per category and is tolerant of the
/// exact spelling used in the database.
IconData categoryIcon(String category) {
  final c = category.toLowerCase();
  if (c.contains('music') || c.contains('concert')) return AppIcons.music;
  if (c.contains('film') || c.contains('movie') || c.contains('cinema')) {
    return AppIcons.film;
  }
  if (c.contains('comedy')) return AppIcons.comedy;
  if (c.contains('workshop') || c.contains('class')) {
    return AppIcons.workshop;
  }
  if (c.contains('sport') || c.contains('fitness')) {
    return AppIcons.sports;
  }
  if (c.contains('food') || c.contains('dine') || c.contains('drink')) {
    return AppIcons.dine;
  }
  if (c.contains('tech') || c.contains('code') || c.contains('startup')) {
    return AppIcons.tech;
  }
  if (c.contains('art') || c.contains('culture') || c.contains('theatre')) {
    return AppIcons.arts;
  }
  if (c.contains('business') || c.contains('network') || c.contains('finance')) {
    return AppIcons.business;
  }
  if (c.contains('education') || c.contains('learn') || c.contains('study')) {
    return AppIcons.education;
  }
  if (c.contains('wellness') || c.contains('health') || c.contains('yoga')) {
    return AppIcons.wellness;
  }
  if (c.contains('social') || c.contains('community') || c.contains('meet')) {
    return AppIcons.people;
  }
  if (c.contains('travel') ||
      c.contains('outdoor') ||
      c.contains('nature') ||
      c.contains('hik')) {
    return AppIcons.outdoors;
  }
  if (c.contains('game') || c.contains('gaming')) return AppIcons.gaming;
  if (c.contains('photo') || c.contains('camera')) {
    return AppIcons.camera;
  }
  return AppIcons.ticket;
}

/// Icon shown on the "All" category chip / filter.
const IconData kAllCategoriesIcon = AppIcons.grid;
