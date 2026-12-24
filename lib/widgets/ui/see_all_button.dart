import 'package:flutter/material.dart';

import '../../theme.dart';
import 'app_icons.dart';

/// Full-width pill button shown under a compact preview when more items exist
/// (e.g. "See all 18 events"). Opens the dedicated full-screen list.
class SeeAllButton extends StatelessWidget {
  const SeeAllButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: context.cluvoLavenderFill,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: CluvoTheme.body(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: CluvoTheme.primary,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    AppIcons.forward,
                    size: 18,
                    color: CluvoTheme.primary,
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
