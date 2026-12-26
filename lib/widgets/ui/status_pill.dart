import 'package:flutter/material.dart';

import '../../theme.dart';

/// Status pills from the design's "Components" page.
enum AppStatusKind {
  confirmed,
  sellingFast,
  cancelled,
  pending,
  newItem,
  upcoming,
  paid,
  refundInitiated,
}

/// Small tinted pill carrying a booking / payment status.
class AppStatusPill extends StatelessWidget {
  const AppStatusPill({super.key, required this.kind, this.label});

  final AppStatusKind kind;
  final String? label;

  (Color bg, Color fg, String text) get _style => switch (kind) {
        AppStatusKind.confirmed => (
            CluvoTheme.successTint,
            CluvoTheme.success,
            'Confirmed',
          ),
        AppStatusKind.sellingFast => (
            CluvoTheme.warningTint,
            CluvoTheme.warning,
            'Selling fast',
          ),
        AppStatusKind.cancelled => (
            CluvoTheme.dangerTint,
            CluvoTheme.error,
            'Cancelled',
          ),
        AppStatusKind.pending => (
            CluvoTheme.lilac,
            CluvoTheme.plum,
            'Pending verification',
          ),
        AppStatusKind.newItem => (
            CluvoTheme.accentTint,
            CluvoTheme.accentDeep,
            'New',
          ),
        AppStatusKind.upcoming => (
            CluvoTheme.milkyFill,
            CluvoTheme.muted,
            'Upcoming',
          ),
        AppStatusKind.paid => (
            CluvoTheme.successTint,
            CluvoTheme.success,
            'Paid',
          ),
        AppStatusKind.refundInitiated => (
            CluvoTheme.accentTint,
            CluvoTheme.accentDeep,
            'Refund initiated',
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg, text) = _style;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
      ),
      child: Text(
        label ?? text,
        style: CluvoTheme.body(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: fg,
          height: 1.25,
        ),
      ),
    );
  }
}
