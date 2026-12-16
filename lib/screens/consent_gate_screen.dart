import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../legal_content.dart';
import '../providers/consent_provider.dart';
import '../theme.dart';
import '../widgets/legal_dialog.dart';
import '../widgets/ui/app_button.dart';

class ConsentGateScreen extends ConsumerStatefulWidget {
  const ConsentGateScreen({super.key});

  @override
  ConsumerState<ConsentGateScreen> createState() => _ConsentGateScreenState();
}

class _ConsentGateScreenState extends ConsumerState<ConsentGateScreen> {
  bool _termsAccepted = false;
  bool _ageConfirmed = false;
  bool _submitting = false;
  String? _error;

  bool get _canContinue =>
      _termsAccepted && _ageConfirmed && !_submitting;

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
    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/login');
                }
              },
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Before you start',
                          style: CluvoTheme.heading(
                            fontSize: 24,
                            height: 1.2,
                            letterSpacing: -0.6,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Please confirm the two items below to continue.',
                          style: CluvoTheme.body(
                            fontSize: 14,
                            color: CluvoTheme.muted,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 22),
                        _CheckCard(
                          value: _termsAccepted,
                          title: 'I accept the Terms and Privacy Policy',
                          body:
                              'Required to create an account and book events.',
                          onChanged: (v) =>
                              setState(() => _termsAccepted = v),
                        ),
                        const SizedBox(height: 10),
                        _CheckCard(
                          value: _ageConfirmed,
                          title:
                              'I confirm I meet the minimum age for events I book',
                          body:
                              'Some events have age limits set by organisers.',
                          onChanged: (v) =>
                              setState(() => _ageConfirmed = v),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _error!,
                            style: CluvoTheme.body(
                              fontSize: 12.5,
                              color: CluvoTheme.error,
                              height: 1.4,
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        Text('READ THE DOCUMENTS', style: CluvoTheme.caption()),
                        const SizedBox(height: 10),
                        _DocRow(
                          title: 'Terms and Conditions',
                          subtitle: 'Rules for booking and attending events',
                          onTap: _openTerms,
                        ),
                        const SizedBox(height: 10),
                        _DocRow(
                          title: 'Privacy Policy',
                          subtitle: 'How we handle your data',
                          onTap: _openPrivacy,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: const BoxDecoration(
                color: CluvoTheme.paper,
                border: Border(top: BorderSide(color: CluvoTheme.line)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Column(
                    children: [
                      AppButton(
                        label: 'Continue',
                        loading: _submitting,
                        onPressed: _canContinue ? _onAccept : null,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Continue is enabled once both boxes are ticked.',
                        textAlign: TextAlign.center,
                        style: CluvoTheme.body(
                          fontSize: 11,
                          color: CluvoTheme.muted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onAccept() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    final ok = await ref
        .read(consentProvider.notifier)
        .record(source: 'mobile');
    if (!mounted) return;
    if (ok) {
      context.go('/home');
    } else {
      setState(() {
        _submitting = false;
        _error = 'Could not record consent. Please try again.';
      });
    }
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: CluvoTheme.appBarHeight,
      child: Row(
        children: [
          const SizedBox(width: 12),
          _CircleIcon(icon: Icons.arrow_back_ios_new_rounded, onTap: onBack),
          Expanded(
            child: Center(
              child: Text(
                'Terms & privacy',
                style: CluvoTheme.body(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: CluvoTheme.ink,
                ),
              ),
            ),
          ),
          const SizedBox(width: 52),
        ],
      ),
    );
  }
}

class _CircleIcon extends StatelessWidget {
  const _CircleIcon({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CluvoTheme.white,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 16, color: CluvoTheme.ink),
        ),
      ),
    );
  }
}

class _CheckCard extends StatelessWidget {
  const _CheckCard({
    required this.value,
    required this.title,
    required this.body,
    required this.onChanged,
  });

  final bool value;
  final String title;
  final String body;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusLg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CheckBox(value: value, onTap: () => onChanged(!value)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: CluvoTheme.body(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: CluvoTheme.ink,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      body,
                      style: CluvoTheme.body(
                        fontSize: 11.5,
                        color: CluvoTheme.muted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckBox extends StatelessWidget {
  const _CheckBox({required this.value, required this.onTap});

  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: value ? CluvoTheme.ink : CluvoTheme.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: value ? CluvoTheme.ink : CluvoTheme.line,
            width: 1.5,
          ),
        ),
        child: value
            ? const Icon(Icons.check_rounded, size: 15, color: CluvoTheme.white)
            : null,
      ),
    );
  }
}

class _DocRow extends StatelessWidget {
  const _DocRow({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: CluvoTheme.body(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: CluvoTheme.ink,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: CluvoTheme.body(
                        fontSize: 11.5,
                        color: CluvoTheme.muted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: CluvoTheme.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
