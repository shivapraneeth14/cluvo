import 'package:supabase_flutter/supabase_flutter.dart';

/// Result of checking the signed-in user's own profile row.
///
/// A suspended user (admin set `profiles.deleted_at`) keeps a valid access
/// token until it expires, so the GoTrue ban alone does not close an app that
/// is already open. The watchdog polls the user's own row (RLS scopes it to
/// self) and signs out as soon as `deleted_at` is set.
enum AccountStatus { active, suspended, expired, unknown }

const accountCheckInterval = Duration(seconds: 60);

const suspendedAccountMessage =
    'Your account has been suspended. Please contact customer support.';

const expiredSessionMessage = 'Your session has expired. Please sign in again.';

/// Decide what the caller should do after reading its own profile row.
///
/// - row without `deleted_at` -> active, stay signed in
/// - row with `deleted_at`    -> suspended, sign out locally
/// - no row + auth error      -> expired/revoked token, sign out locally
/// - anything else            -> unknown, do nothing (transient failure)
AccountStatus classifyAccountStatus(Map<String, dynamic>? row, Object? error) {
  if (row != null) {
    return row['deleted_at'] != null
        ? AccountStatus.suspended
        : AccountStatus.active;
  }
  if (error is PostgrestException) {
    if (error.code == 'PGRST301' || _looksExpired(error.message)) {
      return AccountStatus.expired;
    }
    return AccountStatus.unknown;
  }
  if (error is AuthException && _looksExpired(error.message)) {
    return AccountStatus.expired;
  }
  return AccountStatus.unknown;
}

bool _looksExpired(String message) {
  final lower = message.toLowerCase();
  return lower.contains('jwt') || lower.contains('expired');
}
