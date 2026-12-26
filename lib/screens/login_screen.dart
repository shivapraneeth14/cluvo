import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../legal_content.dart';
import '../providers/auth_provider.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/google_logo.dart';
import '../widgets/legal_dialog.dart';
import '../widgets/ui/app_button.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  static const double _desktopBreakpoint = 1024;

  bool _googleLoading = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(authProvider, (prev, next) {
      if (!mounted) return;
      if (next.session != null && prev?.session != next.session) {
        context.go('/home');
      }
    });
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _googleLoading = true);
    try {
      await clearLocalSessionForOAuth();
      await supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? Uri.base.origin : 'chigzo://login',
        // Otherwise Google silently reuses the last account.
        queryParams: const {'prompt': 'select_account'},
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Google sign-in failed: $e');
      setState(() => _googleLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not sign in with Google. Please try again.'),
        ),
      );
    }
  }

  void _openTerms() => showLegalDialog(
    context,
    title: 'Terms & Conditions',
    sections: termsSections,
  );

  void _openPrivacy() => showLegalDialog(
    context,
    title: 'Privacy Policy',
    sections: privacyPolicySections,
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authProvider);
    final isDesktop = MediaQuery.sizeOf(context).width >= _desktopBreakpoint;

    final form = _LoginForm(
      error: state.error,
      loading: _googleLoading,
      onGoogle: _signInWithGoogle,
      onTerms: _openTerms,
      onPrivacy: _openPrivacy,
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: CluvoTheme.paper,
        body: Row(
          children: [
            const Expanded(flex: 11, child: _LoginHero(desktop: true)),
            Expanded(
              flex: 10,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 48,
                    vertical: 40,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: form,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final height = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    const bottomGap = 36.0;
    const topGap = 28.0;
    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: Column(
        children: [
          SizedBox(
            // A landscape phone keeps the sign-in button on screen.
            height: height < 500
                ? 88 + MediaQuery.paddingOf(context).top
                : (height * 0.46).clamp(240.0, 420.0),
            child: const _LoginHero(),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final available =
                    constraints.maxHeight - topGap - bottomGap - bottomInset;
                // Tablets: the button does not stretch from edge to edge.
                final side = math.max(24.0, (constraints.maxWidth - 420) / 2);
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    side,
                    topGap,
                    side,
                    bottomGap + bottomInset,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: available > 0 ? available : 0,
                    ),
                    child: IntrinsicHeight(
                      child: _LoginForm(
                        error: state.error,
                        loading: _googleLoading,
                        onGoogle: _signInWithGoogle,
                        onTerms: _openTerms,
                        onPrivacy: _openPrivacy,
                        fillHeight: true,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Photo-style brand panel: ink-to-plum gradient, wordmark and a faint
/// asterisk watermark. (The design uses event photography; the app ships no
/// bundled photos, so the panel is drawn from brand shapes instead.)
class _LoginHero extends StatelessWidget {
  const _LoginHero({this.desktop = false});

  final bool desktop;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B2140), CluvoTheme.ink],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -60,
            bottom: -70,
            child: ChigzoAsterisk(
              size: 260,
              color: CluvoTheme.accent.withValues(alpha: 0.16),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: desktop ? 40 : 24,
                vertical: 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ChigzoWordmark(fontSize: 26, color: CluvoTheme.white),
                  const Spacer(),
                  if (desktop) ...[
                    Text(
                      'Good plans\nstart here.',
                      style: CluvoTheme.heading(
                        context: context,
                        fontSize: 32,
                        color: CluvoTheme.white,
                        height: 1.12,
                      ),
                    ),
                    SizedBox(height: CluvoTheme.gap(context, 14)),
                    Text(
                      'Find your people. Find your plans.',
                      style: CluvoTheme.body(
                        fontSize: 16,
                        color: CluvoTheme.white.withValues(alpha: 0.68),
                        height: 1.5,
                      ),
                    ),
                    SizedBox(height: CluvoTheme.gap(context, 40)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginForm extends StatelessWidget {
  const _LoginForm({
    required this.error,
    required this.loading,
    required this.onGoogle,
    required this.onTerms,
    required this.onPrivacy,
    this.fillHeight = false,
  });

  final String? error;
  final bool loading;
  final VoidCallback onGoogle;
  final VoidCallback onTerms;
  final VoidCallback onPrivacy;

  /// On phones the header stays at the top while the Google button and legal
  /// line sit near the bottom of the available area (with breathing room,
  /// not flush to the edge). Desktop keeps the compact centered form.
  final bool fillHeight;

  @override
  Widget build(BuildContext context) {
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Welcome to Chigzo',
          style: CluvoTheme.heading(
            context: context,
            fontSize: 32,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Sign in to book tickets, save events and join the communities '
          'you love.',
          style: CluvoTheme.body(
            fontSize: 14,
            color: CluvoTheme.muted,
            height: 1.55,
          ),
        ),
        if (error != null) ...[
          SizedBox(height: CluvoTheme.gap(context, 20)),
          _LoginError(message: error!),
        ],
      ],
    );

    final actions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GoogleButton(loading: loading, onPressed: onGoogle),
        SizedBox(height: CluvoTheme.gap(context, 20)),
        BrandLegalLine(onTerms: onTerms, onPrivacy: onPrivacy),
      ],
    );

    if (!fillHeight) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          SizedBox(height: CluvoTheme.gap(context, 28)),
          actions,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        header,
        Padding(padding: const EdgeInsets.only(top: 28), child: actions),
      ],
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
        boxShadow: [
          BoxShadow(
            color: CluvoTheme.ink.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: loading ? null : onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (loading)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  const GoogleLogo(size: 20),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    loading ? 'Connecting…' : 'Continue with Google',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: CluvoTheme.body(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: CluvoTheme.ink,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginError extends StatelessWidget {
  const _LoginError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final lower = message.toLowerCase();
    final suspended = lower.contains('suspended') && lower.contains('support');

    return Container(
      padding: CluvoTheme.inset(context, const EdgeInsets.all(14)),
      decoration: BoxDecoration(
        color: CluvoTheme.dangerTint,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: CluvoTheme.body(
              fontSize: 14,
              color: CluvoTheme.error,
              height: 1.45,
            ),
          ),
          if (suspended) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                label: 'Close',
                variant: AppButtonVariant.ghost,
                height: 36,
                expand: false,
                onPressed: () {
                  try {
                    Navigator.of(context).maybePop();
                  } catch (_) {}
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
