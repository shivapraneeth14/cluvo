import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../supabase_client.dart';
import '../utils/account_status.dart';
import 'profile_provider.dart';
import 'community_provider.dart';
import 'notification_provider.dart';
import 'wishlist_provider.dart';
import 'activity_provider.dart';

class AuthState {
  final bool isLoading;
  final String? error;
  final String? successMessage;
  final Session? session;
  final bool usernameAvailable;
  final bool isRecovery;
  final bool checkingUsername;

  const AuthState({
    this.isLoading = false,
    this.error,
    this.successMessage,
    this.session,
    this.usernameAvailable = true,
    this.isRecovery = false,
    this.checkingUsername = false,
  });

  AuthState copyWith({
    bool? isLoading,
    String? error,
    String? successMessage,
    Session? session,
    bool? usernameAvailable,
    bool? isRecovery,
    bool? checkingUsername,
    bool clearError = false,
    bool clearSuccess = false,
    bool clearSession = false,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : error ?? this.error,
      successMessage: clearSuccess
          ? null
          : successMessage ?? this.successMessage,
      session: clearSession ? null : session ?? this.session,
      usernameAvailable: usernameAvailable ?? this.usernameAvailable,
      isRecovery: clearSession ? false : isRecovery ?? this.isRecovery,
      checkingUsername: checkingUsername ?? this.checkingUsername,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  StreamSubscription? _authSub;
  Timer? _accountWatchdog;
  AppLifecycleListener? _lifecycleListener;
  bool _accountCheckInFlight = false;
  bool _accountStatusHandled = false;
  final Ref _ref;

  AuthNotifier(this._ref) : super(const AuthState()) {
    try {
      _init();
      _listenAuthChanges();
      _startAccountWatchdog();
    } catch (_) {
      // Auth initialization failed — state remains empty, user sees login
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _stopAccountWatchdog();
    super.dispose();
  }

  void _init() {
    try {
      state = state.copyWith(session: supabase.auth.currentSession);
    } catch (_) {
      // currentSession unavailable — user stays logged out
    }
  }

  void _listenAuthChanges() {
    try {
      _authSub = supabase.auth.onAuthStateChange.listen(
        (data) {
          try {
            if (data.event == AuthChangeEvent.passwordRecovery) {
              state = state.copyWith(
                session: supabase.auth.currentSession,
                isRecovery: true,
              );
            }
            if (data.event == AuthChangeEvent.signedIn ||
                data.event == AuthChangeEvent.initialSession ||
                data.event == AuthChangeEvent.tokenRefreshed) {
              state = state.copyWith(
                session: data.session ?? supabase.auth.currentSession,
              );
              _accountStatusHandled = false;
              _startAccountWatchdog();
            }
            if (data.event == AuthChangeEvent.signedOut) {
              _stopAccountWatchdog();
              state = state.copyWith(clearSession: true);
              _invalidateDependentProviders();
            }
          } catch (_) {
            // Individual auth event handler failed — ignored
          }
        },
        onError: (_) {
          // Stream error — subscription terminated; auth changes stop being detected
        },
      );
    } catch (_) {
      // Failed to subscribe to auth changes — app continues without realtime auth sync
    }
  }

  void _invalidateDependentProviders() {
    _ref.invalidate(profileProvider);
    _ref.invalidate(myCommunitiesProvider);
    _ref.invalidate(myMembershipsProvider);
    _ref.invalidate(myRegistrationsProvider);
    _ref.invalidate(myPaymentsProvider);
    _ref.invalidate(notificationsProvider);
    _ref.invalidate(unreadCountProvider);
    _ref.invalidate(wishlistProvider);
  }

  // --- Suspension watchdog -------------------------------------------------
  //
  // A ban blocks new tokens but leaves an already-issued access token valid
  // until it expires, so a suspended user with the app open would otherwise
  // stay inside it. Poll the user's own profile row (RLS limits it to self)
  // and sign out locally as soon as an admin sets `profiles.deleted_at`.

  void _startAccountWatchdog() {
    if (_accountWatchdog != null) return;
    if (supabase.auth.currentSession == null) return;
    _accountWatchdog = Timer.periodic(
      accountCheckInterval,
      (_) => _checkAccountStatus(),
    );
    try {
      _lifecycleListener ??= AppLifecycleListener(
        onResume: () => _checkAccountStatus(),
      );
    } catch (_) {
      // Lifecycle listener unavailable (tests/headless) — the timer still runs.
    }
    unawaited(_checkAccountStatus());
  }

  void _stopAccountWatchdog() {
    _accountWatchdog?.cancel();
    _accountWatchdog = null;
    _lifecycleListener?.dispose();
    _lifecycleListener = null;
  }

  /// Signs the user out when an admin suspends the account, or when the token
  /// has expired and cannot be refreshed. Transient network errors are ignored
  /// so a flaky connection never logs anyone out.
  Future<void> _checkAccountStatus() async {
    if (_accountCheckInFlight || _accountStatusHandled) return;
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) {
      _stopAccountWatchdog();
      return;
    }
    _accountCheckInFlight = true;
    try {
      final row = await supabase
          .from('profiles')
          .select('deleted_at')
          .eq('id', userId)
          .maybeSingle();
      final status = classifyAccountStatus(row, null);
      if (status == AccountStatus.suspended ||
          status == AccountStatus.expired) {
        await _forceSignOut(status);
      }
    } on PostgrestException catch (error) {
      if (classifyAccountStatus(null, error) == AccountStatus.expired) {
        await _forceSignOut(AccountStatus.expired);
      }
    } on AuthException catch (error) {
      if (classifyAccountStatus(null, error) == AccountStatus.expired) {
        await _forceSignOut(AccountStatus.expired);
      }
    } catch (_) {
      // Network or unexpected failure — keep the user signed in.
    } finally {
      _accountCheckInFlight = false;
    }
  }

  Future<void> _forceSignOut(AccountStatus status) async {
    if (_accountStatusHandled) return;
    _accountStatusHandled = true;
    _stopAccountWatchdog();
    final message = status == AccountStatus.suspended
        ? suspendedAccountMessage
        : expiredSessionMessage;
    state = state.copyWith(clearSession: true, error: message);
    _invalidateDependentProviders();
    try {
      await supabase.auth
          .signOut(scope: SignOutScope.local)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Local state is already cleared; a failed sign-out must not keep a
      // suspended user inside the app.
    }
  }

  void setError(String message) {
    state = state.copyWith(error: message, clearSuccess: true);
  }

  void clearMessages() {
    state = state.copyWith(clearError: true, clearSuccess: true);
  }

  void clearSuccess() {
    state = state.copyWith(clearSuccess: true);
  }

  Future<void> checkSession() async {
    try {
      state = state.copyWith(session: supabase.auth.currentSession);
    } catch (_) {
      state = state.copyWith(clearSession: true);
    }
  }

  Future<bool> checkUsername(String username) async {
    state = state.copyWith(checkingUsername: true);
    try {
      final response = await supabase.functions
          .invoke('check-username', body: {'username': username.trim()})
          .timeout(const Duration(seconds: 10));
      final available = response.data['available'] as bool;
      state = state.copyWith(
        checkingUsername: false,
        usernameAvailable: available,
      );
      return available;
    } on FunctionException {
      state = state.copyWith(
        checkingUsername: false,
        usernameAvailable: false,
        error: 'Could not check username right now. Please try again.',
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        checkingUsername: false,
        usernameAvailable: false,
        error: 'Could not verify username. Check your connection.',
      );
      return false;
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      await supabase.auth.signOut().timeout(const Duration(seconds: 10));
    } on AuthException catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyAuthError(e.message),
      );
      return;
    } on TimeoutException {
      // API hung — still clear local state
    } catch (_) {
      // Network error — still clear local state
    }
    state = state.copyWith(isLoading: false, clearSession: true);
  }

  String _friendlyAuthError(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('banned') ||
        lower.contains('user_banned') ||
        lower.contains('suspended')) {
      return 'Your account has been suspended. Please contact customer support.';
    }
    if (message.contains('Invalid login credentials')) {
      return 'Invalid email or password. Please try again.';
    }
    if (message.contains('Email not confirmed')) {
      return 'Please confirm your email address.';
    }
    if (message.contains('User already registered')) {
      return 'An account with this email already exists.';
    }
    return message;
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref);
});
