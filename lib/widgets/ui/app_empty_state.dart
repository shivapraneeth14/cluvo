import 'package:flutter/material.dart';

import '../../theme.dart';
import 'app_button.dart';

/// Empty state from the design: tinted circle, headline, body, optional CTA.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.actionLabel,
    this.onAction,
    this.tint,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? tint;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: tint ?? CluvoTheme.lilac,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 30,
              color: iconColor ?? CluvoTheme.plum,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: CluvoTheme.heading(context: context, fontSize: 17, letterSpacing: -0.3),
          ),
          if (body != null) ...[
            const SizedBox(height: 6),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: CluvoTheme.body(
                fontSize: 13,
                color: CluvoTheme.muted,
                height: 1.5,
              ),
            ),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: 20),
            AppButton(
              label: actionLabel!,
              onPressed: onAction,
              expand: false,
              height: 44,
            ),
          ],
        ],
      ),
    );
  }
}
