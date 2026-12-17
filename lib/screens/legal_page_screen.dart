import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../legal_content.dart';
import '../theme.dart';
import '../widgets/ui/page_header.dart';

/// Legal hub (p40): segmented switch between the Terms & Conditions and the
/// Privacy Policy, rendered in full from the bundled legal content.
class LegalPageScreen extends StatefulWidget {
  const LegalPageScreen({super.key, required this.initialTab});

  /// 0 = Terms & Conditions, 1 = Privacy Policy.
  final int initialTab;

  @override
  State<LegalPageScreen> createState() => _LegalPageScreenState();
}

class _LegalPageScreenState extends State<LegalPageScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final doc = _tab == 0
        ? (title: 'Terms and Conditions', sections: termsSections)
        : (title: 'Privacy Policy', sections: privacyPolicySections);

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PageHeader(
              title: 'Legal',
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/profile');
                }
              },
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                    children: [
                      _LegalSegmented(
                        index: _tab,
                        labels: const ['Terms & Conditions', 'Privacy Policy'],
                        onChanged: (i) => setState(() => _tab = i),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        doc.title,
                        style: CluvoTheme.heading(
                          context: context,
                          fontSize: 28,
                          height: 1.12,
                          letterSpacing: -0.7,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Version $consentVersion',
                        style: CluvoTheme.body(
                          fontSize: 13,
                          color: CluvoTheme.muted,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: CluvoTheme.white,
                          borderRadius: BorderRadius.circular(
                            CluvoTheme.radiusCard,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final section in doc.sections) ...[
                              Text(
                                section.title,
                                style: CluvoTheme.body(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: CluvoTheme.ink,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                section.body,
                                style: CluvoTheme.body(
                                  fontSize: 14,
                                  color: CluvoTheme.muted,
                                  height: 1.55,
                                ),
                              ),
                              const SizedBox(height: 18),
                            ],
                          ],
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
}

class _LegalSegmented extends StatelessWidget {
  const _LegalSegmented({
    required this.index,
    required this.labels,
    required this.onChanged,
  });

  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEFEAE2),
        borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
      ),
      // Explicit inner height so the active white pill fills the segment.
      child: SizedBox(
        height: CluvoTheme.scaledMinHeight(context, 40),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? CluvoTheme.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(
                      CluvoTheme.radiusPill,
                    ),
                  ),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CluvoTheme.body(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: i == index
                          ? CluvoTheme.ink
                          : CluvoTheme.muted,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const LegalPageScreen(initialTab: 0);
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const LegalPageScreen(initialTab: 1);
}
