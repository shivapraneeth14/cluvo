import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

/// Central environment configuration.
///
/// PERMANENT RULE: environment values are injected ONLY at build time via
/// `--dart-define` (local scripts/run.sh, CI --dart-define-from-file,
/// Vercel --dart-define). No environment defaults or hardcoded values are
/// allowed in source code. Missing or invalid values make the app refuse to
/// start (ensureConfigured) instead of silently picking an environment.
/// Enforced by CI (scripts/check-env-hygiene.sh) and documented in
/// docs/ENV.md.
class AppConfig {
  static const String appEnv = String.fromEnvironment('APP_ENV');

  /// Supabase project URL (required).
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Supabase anonymous key (required).
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// Expected Supabase project refs for strict identity validation when APP_ENV
  /// is explicitly set. Activation is deferred until these are provided in
  /// CI/Vercel/build commands.
  static const String supabaseProjectRefDev = String.fromEnvironment(
    'SUPABASE_PROJECT_REF_DEV',
  );
  static const String supabaseProjectRefProd = String.fromEnvironment(
    'SUPABASE_PROJECT_REF_PROD',
  );

  /// Cloudinary uploads are signed by the Supabase Edge Function, so no
  /// Cloudinary credentials (public or secret) are read by the app.

  /// Razorpay publishable key (optional; payments degrade gracefully when
  /// absent). When APP_ENV is active and key is present, its mode is validated
  /// against the selected environment.
  static const String razorpayKeyId = String.fromEnvironment('RAZORPAY_KEY_ID');

  /// Public website origin used for shared links (e.g. https://chigzo.com)
  /// and for matching incoming App Links.
  static const String shareBaseUrl = String.fromEnvironment('SHARE_BASE_URL');

  /// Environment label, if explicitly provided.
  static String? get envLabel {
    final normalized = normalizeAppEnv(appEnv);
    return normalized == 'legacy' ? null : normalized;
  }

  static const List<String> allowedEnvs = <String>[
    'development',
    'test',
    'staging',
    'production',
  ];

  /// Returns the names of any required --dart-define values that are missing
  /// or still blank. Used by ensureConfigured() at startup and by tests.
  static List<String> missingRequired([Map<String, String>? values]) {
    final v = values ?? currentValues();
    final missing = <String>[];
    void require(String key) {
      final value = v[key];
      if (value == null || value.trim().isEmpty) missing.add(key);
    }

    require('SUPABASE_URL');
    require('SUPABASE_ANON_KEY');
    return missing;
  }

  @visibleForTesting
  static Map<String, String> currentValues() => <String, String>{
    'APP_ENV': appEnv,
    'SUPABASE_URL': supabaseUrl,
    'SUPABASE_ANON_KEY': supabaseAnonKey,
    'SUPABASE_PROJECT_REF_DEV': supabaseProjectRefDev,
    'SUPABASE_PROJECT_REF_PROD': supabaseProjectRefProd,
    'RAZORPAY_KEY_ID': razorpayKeyId,
    'SHARE_BASE_URL': shareBaseUrl,
  };

  @visibleForTesting
  static String normalizeAppEnv(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'legacy';
    if (allowedEnvs.contains(trimmed)) return trimmed;
    throw StateError(
      'Invalid APP_ENV "$trimmed". Allowed: ${allowedEnvs.join(', ')}.',
    );
  }

  @visibleForTesting
  static String parseSupabaseProjectRef(String url) {
    final uri = Uri.tryParse(url.trim());
    final host = uri?.host.toLowerCase() ?? '';
    final isLocal =
        host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2';
    if (isLocal) {
      if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
        throw StateError('Local SUPABASE_URL must be a valid http(s) URL.');
      }
      return 'local';
    }
    if (uri == null || uri.scheme != 'https') {
      throw StateError(
        'SUPABASE_URL must be a valid Supabase URL (https://<project-ref>.supabase.co or local http://127.0.0.1:54321).',
      );
    }
    const suffix = '.supabase.co';
    if (!host.endsWith(suffix) || host == suffix) {
      throw StateError(
        'SUPABASE_URL must be a Supabase project URL like https://<project-ref>.supabase.co.',
      );
    }
    final ref = host.substring(0, host.length - suffix.length);
    if (ref.isEmpty || ref.contains('.')) {
      throw StateError(
        'SUPABASE_URL must be a Supabase project URL like https://<project-ref>.supabase.co.',
      );
    }
    return ref;
  }

  @visibleForTesting
  static String expectedSupabaseRefForEnv(
    String mode, {
    String? dev,
    String? prod,
  }) {
    final devRef = dev?.trim() ?? '';
    final prodRef = prod?.trim() ?? '';
    if (devRef.isEmpty || prodRef.isEmpty) {
      final missing = <String>[
        if (devRef.isEmpty) 'SUPABASE_PROJECT_REF_DEV',
        if (prodRef.isEmpty) 'SUPABASE_PROJECT_REF_PROD',
      ].join(', ');
      throw StateError(
        'Missing $missing while APP_ENV=$mode. Set explicit, distinct project refs to activate strict environment validation.',
      );
    }
    if (devRef == prodRef) {
      throw StateError(
        'SUPABASE_PROJECT_REF_DEV and SUPABASE_PROJECT_REF_PROD must be different when strict environment validation is active.',
      );
    }
    return mode == 'production' ? prodRef : devRef;
  }

  @visibleForTesting
  static String? validateRazorpayMode(String mode, String? razorpayKeyId) {
    final key = razorpayKeyId?.trim() ?? '';
    if (key.isEmpty) return null; // optional in mobile
    final isTest = key.startsWith('rzp_test_');
    final isLive = key.startsWith('rzp_live_');
    if (!isTest && !isLive) {
      throw StateError(
        'RAZORPAY_KEY_ID must start with rzp_test_ or rzp_live_ when provided.',
      );
    }
    final keyMode = isLive ? 'live' : 'test';
    if (mode == 'legacy') return keyMode;
    if (mode == 'production' && !isLive) {
      throw StateError(
        'APP_ENV=production requires an rzp_live_ Razorpay key when RAZORPAY_KEY_ID is set.',
      );
    }
    if (mode != 'production' && !isTest) {
      throw StateError(
        'APP_ENV=$mode requires an rzp_test_ Razorpay key when RAZORPAY_KEY_ID is set.',
      );
    }
    return keyMode;
  }

  /// Throws [StateError] with an actionable message when validation fails.
  /// Call this before runApp() and before any Supabase/Razorpay access.
  @visibleForTesting
  static void validateValues(Map<String, String> values) {
    final missing = missingRequired(values);
    if (missing.isNotEmpty) {
      final msg = 'Missing required --dart-define: ${missing.join(', ')}.';
      if (kIsWeb) {
        throw StateError(
          '$msg Configure them in Vercel Environment Variables.',
        );
      } else {
        throw StateError(
          '$msg Run via scripts/run.sh (test/prod) or pass them on the CLI.',
        );
      }
    }

    final mode = normalizeAppEnv(values['APP_ENV']);
    final projectRef = parseSupabaseProjectRef(values['SUPABASE_URL'] ?? '');
    if (mode != 'legacy') {
      final expected = expectedSupabaseRefForEnv(
        mode,
        dev: values['SUPABASE_PROJECT_REF_DEV'],
        prod: values['SUPABASE_PROJECT_REF_PROD'],
      );
      if (projectRef != expected) {
        throw StateError(
          'Supabase project ref mismatch for APP_ENV=$mode: expected "$expected" but got "$projectRef". '
          'Refusing to start to prevent cross-environment data access.',
        );
      }
    }

    validateRazorpayMode(mode, values['RAZORPAY_KEY_ID']);
  }

  /// Throws [StateError] with an actionable message when any required
  /// --dart-define is missing. Call this before runApp() and before any
  /// Supabase access so a misconfigured build fails loudly and immediately
  /// instead of silently using the wrong environment.
  static void ensureConfigured() {
    validateValues(currentValues());
  }
}

const String appDeepLinkBase = 'chigzo://';

/// Builds the public share URL for an event or community.
///
/// Uses [baseUrl] (defaults to [AppConfig.shareBaseUrl]) so the link is a
/// normal https website URL that opens the app when installed (App Links /
/// Universal Links) and the website otherwise. Falls back to the web origin
/// on Flutter web and to the `chigzo://` scheme on native when no base URL is
/// configured (local tests / unset environments).
String buildShareUrl(String type, String id, {String? baseUrl}) {
  final raw = (baseUrl ?? AppConfig.shareBaseUrl).trim();
  if (raw.isNotEmpty) {
    final base = raw.replaceFirst(RegExp(r'/+$'), '');
    return '$base/$type/$id';
  }
  if (kIsWeb) return '${Uri.base.origin}/$type/$id';
  return '$appDeepLinkBase$type/$id';
}
