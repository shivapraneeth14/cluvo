import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What to tell people when something did not load. The technical reason goes to
/// the debug log only; it never helps the person reading it.
String loadErrorText(Object error) {
  if (kDebugMode) debugPrint('Load failed: $error');
  return _isConnection(error)
      ? 'Check your connection and try again.'
      : 'Something went wrong on our side. Please try again.';
}

/// The server answered that there is no such item, or that the id is not one.
bool isMissing(Object error) =>
    error is PostgrestException &&
    (error.code == 'PGRST116' || error.code == '22P02');

bool _isConnection(Object error) {
  if (error is TimeoutException) return true;
  // Matched by text: the socket types do not exist in the web build.
  final text = error.toString().toLowerCase();
  return const [
    'socketexception',
    'clientexception',
    'failed host lookup',
    'failed to fetch',
    'connection refused',
    'connection closed',
    'network is unreachable',
    'timeoutexception',
  ].any(text.contains);
}
