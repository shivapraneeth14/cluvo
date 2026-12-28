import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'services/secure_local_storage.dart';
import 'app.dart';
import 'config.dart';
import 'supabase_client.dart';
import 'theme.dart';
import 'services/deep_link_service.dart';
import 'services/pending_payments.dart';
import 'providers/pending_route_provider.dart';
import 'providers/theme_provider.dart';
import 'url_strategy_stub.dart'
    if (dart.library.js_interop) 'url_strategy_web.dart';
import 'widgets/launch_splash.dart';
import 'widgets/ui/app_icons.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  configureUrlStrategy();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    return true;
  };

  // Everything runs inside a guarded zone: uncaught async errors land in the
  // handler below instead of killing the process. Framework errors are still
  // routed through FlutterError.onError above.
  await runZonedGuarded(_bootstrap, (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack, library: 'zone'),
    );
  });
}

Future<void> _bootstrap() async {
  // Draw at once; the connection is set up while the opening plays.
  runApp(const StartupSplash());

  try {
    AppConfig.ensureConfigured();
  } catch (e) {
    runApp(_ErrorApp(message: e.toString()));
    return;
  }

  try {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
      // Native builds keep the session in the platform keystore; the web build
      // has no native keystore, so it keeps supabase_flutter's default storage.
      authOptions: kIsWeb
          ? const FlutterAuthClientOptions()
          : FlutterAuthClientOptions(
              localStorage: SecureLocalStorage(const FlutterSecureStorage()),
            ),
    );
  } catch (e) {
    runApp(
      _ErrorApp(
        message:
            'Could not connect to the server. '
            'Please check your internet connection and restart the app.\n\n'
            'Error: $e',
      ),
    );
    return;
  }

  try {
    if (!kIsWeb) {
      DeepLinkService(navigatorKey: navigatorKey).init();
    }
  } catch (e) {
    // Deep link service failed — app continues without deep link handling
  }

  String? pendingRoute;
  try {
    pendingRoute = await restorePendingRoute();
  } catch (e) {
    // Pending route restore failed — app continues without it
  }

  // The app was stopped during a payment: open that event, which asks the
  // server for the result.
  if (pendingRoute == null && !kIsWeb) {
    final events = await PendingPayments.interrupted(
      Supabase.instance.client.auth.currentUser?.id,
    );
    if (events.isNotEmpty) pendingRoute = '/events/${events.first}';
  }

  final savedThemeMode = await loadSavedThemeMode();

  runApp(
    ProviderScope(
      overrides: [
        pendingRouteProvider.overrideWith((ref) => pendingRoute),
        themeModeProvider.overrideWith(
          (ref) => ThemeModeNotifier(initial: savedThemeMode),
        ),
      ],
      child: CluvoApp(),
    ),
  );
}

class _ErrorApp extends StatelessWidget {
  final String message;

  const _ErrorApp({required this.message});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: context.cluvoBackground,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    AppIcons.offline,
                    size: 64,
                    color: CluvoTheme.primary,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Connection Error',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: context.cluvoTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: context.cluvoTextSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: () {
                      // Re-attempt initialization by restarting the app
                      main();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CluvoTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 14,
                      ),
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
