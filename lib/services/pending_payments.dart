import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which checkouts were opened, so that a payment is still followed
/// up when Android stopped the app in the meantime. Holds only the user, the
/// event and the time; the server alone decides whether it was paid.
class PendingPayments {
  static const _key = 'pending_payments';
  static const _maxAge = Duration(hours: 24);

  /// Checkouts opened since the app started: the event page follows these itself.
  static final Set<String> _openedHere = {};

  /// True while an event page waits for the result of a checkout it opened.
  static bool checkoutOpen = false;

  static Future<Map<String, dynamic>> _read(SharedPreferences prefs) async {
    try {
      final notes = Map<String, dynamic>.from(
        jsonDecode(prefs.getString(_key) ?? '{}') as Map,
      );
      final oldest = DateTime.now().subtract(_maxAge).millisecondsSinceEpoch;
      notes.removeWhere(
        (_, note) => note is! Map || note['at'] is! int || note['at'] < oldest,
      );
      return notes;
    } catch (_) {
      return {};
    }
  }

  /// Never throws: a payment must not fail because the note cannot be saved.
  static Future<void> save(String eventId, String userId) async {
    _openedHere.add(eventId);
    try {
      final prefs = await SharedPreferences.getInstance();
      final notes = await _read(prefs);
      notes[eventId] = {
        'user': userId,
        'at': DateTime.now().millisecondsSinceEpoch,
      };
      await prefs.setString(_key, jsonEncode(notes));
    } catch (_) {}
  }

  static Future<void> clear(String eventId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notes = await _read(prefs);
      if (notes.remove(eventId) == null) return;
      await prefs.setString(_key, jsonEncode(notes));
    } catch (_) {}
  }

  /// This user's events whose checkout was cut off by a restart, newest first.
  static Future<List<String>> interrupted(String? userId) async {
    if (userId == null) return [];
    try {
      final notes = await _read(await SharedPreferences.getInstance());
      final events = [
        for (final note in notes.entries)
          if (note.value['user'] == userId && !_openedHere.contains(note.key))
            note.key,
      ];
      return events
        ..sort((a, b) => (notes[b]['at'] as int) - (notes[a]['at'] as int));
    } catch (_) {
      return [];
    }
  }

  /// Makes the next read behave like a fresh start of the app.
  static void simulateRestart() => _openedHere.clear();
}
