import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'main.dart';
import 'providers/auth_provider.dart';
import 'providers/consent_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/pending_route_provider.dart';
import 'providers/theme_provider.dart';
import 'theme.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/consent_gate_screen.dart';
import 'screens/main_shell.dart';
import 'screens/home_screen.dart';
import 'screens/search_screen.dart';
import 'screens/location_screen.dart';
import 'screens/communities_screen.dart';
import 'screens/community_detail_screen.dart';
import 'screens/events_screen.dart';
import 'screens/events_browse_screen.dart';
import 'screens/event_detail_screen.dart';
import 'screens/dine_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/legal_page_screen.dart';
import 'screens/my_registrations_screen.dart';
import 'screens/my_payments_screen.dart';
import 'screens/payment_detail_screen.dart';
import 'screens/ticket_screen.dart';
import 'screens/wishlist_screen.dart';
import 'providers/location_provider.dart';
import 'widgets/launch_splash.dart';
import 'widgets/ui/app_icons.dart';
import 'widgets/ui/motion.dart';

/// Where a signed-out person goes from [location]. The loading route is not a
/// place to stay: a sign-in the server refuses at launch ends up signed out
/// while it is showing, and nothing else would move them on.
String? signedOutRedirect(String location) =>
    location == '/login' || location == '/signup' ? null : '/login';

class CluvoApp extends ConsumerStatefulWidget {
  const CluvoApp({super.key});

  @override
  ConsumerState<CluvoApp> createState() => _CluvoAppState();
}

class _CluvoAppState extends ConsumerState<CluvoApp> {
  final _openingOver = Completer<void>();
  late GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = GoRouter(
      navigatorKey: navigatorKey,
      initialLocation: '/splash',
      redirect: _redirect,
      errorBuilder: (context, state) => Scaffold(
        backgroundColor: context.cluvoBackground,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    AppIcons.linkBroken,
                    size: 48,
                    color: context.cluvoTextSecondary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Page not found: "${state.uri.toString()}"',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.cluvoTextSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      routes: [
        GoRoute(path: '/', redirect: (_, _) => '/splash'),
        GoRoute(
          path: '/splash',
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: '/login',
          pageBuilder: (context, state) => CustomTransitionPage(
            key: state.pageKey,
            child: const LoginScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0, 1),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOut,
                          ),
                        ),
                    child: child,
                  );
                },
          ),
        ),
        GoRoute(
          path: '/signup',
          pageBuilder: (context, state) => CustomTransitionPage(
            key: state.pageKey,
            child: const LoginScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0, 1),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOut,
                          ),
                        ),
                    child: child,
                  );
                },
          ),
        ),
        GoRoute(
          path: '/consent',
          builder: (context, state) => const ConsentGateScreen(),
        ),
        GoRoute(
          path: '/edit-profile',
          builder: (context, state) => const EditProfileScreen(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationsScreen(),
        ),
        GoRoute(
          path: '/search',
          pageBuilder: (context, state) => CustomTransitionPage(
            key: state.pageKey,
            child: SearchScreen(initialQuery: state.uri.queryParameters['q']),
            transitionDuration: const Duration(milliseconds: 380),
            reverseTransitionDuration: const Duration(milliseconds: 300),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  final curved = CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                    reverseCurve: Curves.easeInCubic,
                  );
                  return FadeTransition(
                    opacity: curved,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.06),
                        end: Offset.zero,
                      ).animate(curved),
                      child: child,
                    ),
                  );
                },
          ),
        ),
        GoRoute(
          path: '/location',
          builder: (context, state) => const LocationScreen(),
        ),
        GoRoute(
          path: '/legal/terms',
          builder: (context, state) => const TermsPage(),
        ),
        GoRoute(
          path: '/legal/privacy',
          builder: (context, state) => const PrivacyPage(),
        ),
        GoRoute(
          path: '/payments/:id',
          builder: (context, state) =>
              PaymentDetailScreen(paymentId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/refunds/:id',
          builder: (context, state) =>
              PaymentDetailScreen(historyId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/ticket/:id',
          builder: (context, state) =>
              TicketScreen(registrationId: state.pathParameters['id']!),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              MainShell(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/home',
                  builder: (context, state) =>
                      const RiseGroup(child: HomeScreen()),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/events',
                  builder: (context, state) =>
                      const RiseGroup(child: EventsScreen()),
                ),
                GoRoute(
                  path: '/events/all',
                  builder: (context, state) =>
                      const RiseGroup(child: EventsBrowseScreen()),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/communities',
                  builder: (context, state) =>
                      const RiseGroup(child: CommunitiesScreen()),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/dine',
                  builder: (context, state) => const DineScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/profile',
                  builder: (context, state) => const ProfileScreen(),
                  routes: [
                    GoRoute(
                      path: 'registrations',
                      builder: (context, state) =>
                          const MyRegistrationsScreen(),
                    ),
                    GoRoute(
                      path: 'payments',
                      builder: (context, state) => const MyPaymentsScreen(),
                    ),
                    GoRoute(
                      path: 'wishlist',
                      builder: (context, state) =>
                          const RiseGroup(child: WishlistScreen()),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        // Detail screens live at the top level (outside the StatefulShellRoute)
        // so they can be pushed from any context — including root-level routes
        // like `/search`. Pushing a shell-branch route while another shell is
        // mounted below triggers a Navigator key collision, so these must not
        // be nested inside the shell branches.
        //
        // They must also be declared AFTER the shell route: go_router matches
        // top-level routes in declaration order (first non-empty wins) and does
        // not prefer static segments, so `/events/:id` declared earlier would
        // shadow the shell's literal `/events/all` listing route (and likewise
        // `/events/:id` vs `/events/all`).
        GoRoute(
          path: '/events/:id',
          pageBuilder: (context, state) => PosterPage<void>(
            key: state.pageKey,
            name: state.name ?? state.path,
            arguments: <String, String>{
              ...state.pathParameters,
              ...state.uri.queryParameters,
            },
            restorationId: state.pageKey.value,
            eventId: state.pathParameters['id']!,
            // Keyed by id, so a link to another event opens that event.
            child: EventDetailScreen(
              key: ValueKey(state.pathParameters['id']),
              id: state.pathParameters['id']!,
            ),
          ),
        ),
        GoRoute(
          path: '/communities/:id',
          builder: (context, state) => CommunityDetailScreen(
            key: ValueKey(state.pathParameters['id']),
            id: state.pathParameters['id']!,
          ),
        ),
      ],
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(locationControllerProvider.notifier)
          .detectOnLaunch(openingOver: _openingOver.future);
    });
  }

  String? _redirect(BuildContext context, GoRouterState state) {
    final auth = ref.read(authProvider);
    final loggedIn = auth.session != null;
    final location = state.uri.toString();
    final pendingRoute = ref.read(pendingRouteProvider);
    final consent = ref.read(consentProvider);

    if (location == '/') return '/splash';

    final authPaths = ['/splash', '/login', '/signup'];

    if (!loggedIn && !authPaths.contains(location) && _isSharePath(location)) {
      ref.read(pendingRouteProvider.notifier).state = location;
      unawaited(savePendingRoute(location));
      return '/login';
    }

    if (loggedIn) {
      // Consent status unknown: wait on the splash/loading screen instead of
      // showing the gate. "Not answered yet" is not the same as "declined" —
      // routing to /consent here makes already-consented users see the gate
      // for the duration of the server check. The router refreshes as soon as
      // the consent provider resolves (see the listen below).
      final consentPending = consent.upToDate == null && consent.error == null;
      if (consentPending) {
        if (location == '/splash') return null;
        _rememberLink(location);
        return '/splash';
      }
      // Only force the gate when the server said consent is missing/outdated,
      // or when the check failed (fail closed).
      if (consent.upToDate != true && location != '/consent') {
        _rememberLink(location);
        return '/consent';
      }
      if (consent.upToDate == true && location == '/consent') {
        if (pendingRoute != null) {
          ref.read(pendingRouteProvider.notifier).state = null;
          unawaited(clearPendingRoute());
          return location == pendingRoute ? '/home' : pendingRoute;
        }
        return '/home';
      }
      if (pendingRoute != null && location != '/consent') {
        ref.read(pendingRouteProvider.notifier).state = null;
        unawaited(clearPendingRoute());
        return location == pendingRoute ? null : pendingRoute;
      }
      if (authPaths.contains(location)) {
        return '/home';
      }
    }
    if (!loggedIn) return signedOutRedirect(location);
    return null;
  }

  /// Sign-in, consent and link rules above have picked a page.
  bool _pastSplash() {
    final path = _router.routerDelegate.currentConfiguration.uri.path;
    return path.isNotEmpty && path != '/' && path != '/splash';
  }

  /// A link that arrives before the consent answer opens right after it.
  void _rememberLink(String location) {
    if (_isSharePath(location)) {
      ref.read(pendingRouteProvider.notifier).state = location;
    }
  }

  bool _isSharePath(String location) =>
      location.startsWith('/communities') || location.startsWith('/events');

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    ref.listen<AuthState>(authProvider, (_, next) {
      ref.read(notificationsRealtimeProvider).sync(next.session?.user.id);
      // The consent provider starts its own server-side check when a session
      // appears; its listener below refreshes the router once resolved.
      _router.refresh();
    });
    ref.listen<ConsentState>(consentProvider, (_, _) {
      if (mounted) _router.refresh();
    });
    ref
        .read(notificationsRealtimeProvider)
        .sync(ref.read(authProvider).session?.user.id);
    return MaterialApp.router(
      title: 'chigzo',
      debugShowCheckedModeBanner: false,
      theme: CluvoTheme.lightTheme,
      darkTheme: CluvoTheme.darkTheme,
      themeMode: themeMode,
      builder: (context, child) {
        ErrorWidget.builder = (errorDetails) => Scaffold(
          backgroundColor: context.cluvoBackground,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      AppIcons.alert,
                      size: 48,
                      color: context.cluvoTextSecondary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Something went wrong. Please restart the app.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.cluvoTextSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // The customer's own text size is respected, only capped at
        // maxTextScale. Narrow screens never shrink it.
        final media = MediaQuery.of(context);
        final resolvedScaler = CluvoTheme.resolveTextScaler(media.textScaler);
        return MediaQuery(
          data: media.copyWith(textScaler: resolvedScaler),
          child: LaunchSplash(
            arrived: _pastSplash,
            onFinished: _openingOver.complete,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      routerConfig: _router,
    );
  }
}
