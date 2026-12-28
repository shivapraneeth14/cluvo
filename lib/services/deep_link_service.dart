import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'pending_payments.dart';

class DeepLinkService {
  final AppLinks _appLinks = AppLinks();
  final GlobalKey<NavigatorState> navigatorKey;

  DeepLinkService({required this.navigatorKey});

  int _latestLink = 0;

  static const _shareHosts = {'chigzo.com', 'www.chigzo.com'};

  /// Resolves an incoming link to an in-app route (`/events/<id>` or
  /// `/communities/<id>`), or null when the link is not ours.
  ///
  /// Accepts:
  /// - `https://chigzo.com/(events|communities)/<id>`
  /// - `https://www.chigzo.com/(events|communities)/<id>`
  /// - `chigzo://(events|communities)/<id>` (legacy custom scheme)
  static String? routeFor(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    String? type;
    String? id;

    if (scheme == 'https' || scheme == 'http') {
      if (!_shareHosts.contains(uri.host.toLowerCase())) return null;
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segments.length >= 2 &&
          (segments[0] == 'events' || segments[0] == 'communities')) {
        type = segments[0];
        id = segments[1];
      }
    } else if (scheme == 'chigzo') {
      final host = uri.host.toLowerCase();
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if ((host == 'events' || host == 'communities') && segments.isNotEmpty) {
        type = host;
        id = segments[0];
      } else if (segments.length >= 2 &&
          (segments[0] == 'events' || segments[0] == 'communities')) {
        type = segments[0];
        id = segments[1];
      }
    }

    if (type == null || id == null || id.isEmpty) return null;
    return '/$type/$id';
  }

  void init() {
    _appLinks
        .getInitialLink()
        .then((uri) {
          if (uri != null) _handleUri(uri);
        })
        .catchError((_) {
          // AppLinks initial link failed — app continues without initial deep link
        });

    _appLinks.uriLinkStream.listen(
      _handleUri,
      onError: (_) {
        // Stream error — running links stop working for this session
      },
    );
  }

  void _handleUri(Uri uri) {
    try {
      final route = routeFor(uri);
      if (route == null) return;
      unawaited(openRoute(route));
    } catch (_) {
      // Malformed URI — ignore
    }
  }

  /// Waits for the router's navigator to mount before navigating so cold-start
  /// links are not dropped by an arbitrary fixed delay. An open checkout is
  /// finished first, because its page has to receive the result.
  @visibleForTesting
  Future<void> openRoute(String route) async {
    final link = ++_latestLink;
    while (PendingPayments.checkoutOpen) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    if (link != _latestLink) return;
    for (var attempt = 0; attempt < 50; attempt++) {
      final ctx = navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        try {
          ctx.go(route);
        } catch (_) {
          // Navigation failed — user stays on current screen
        }
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}
