import 'package:flutter/material.dart';

import '../../theme.dart';
import '../../utils/cancellation_terms.dart';

/// For people who booked before the date changed.
class RescheduledBanner extends StatelessWidget {
  const RescheduledBanner({
    super.key,
    required this.terms,
    required this.paid,
    this.onCantAttend,
  });

  final CancellationTerms terms;
  final bool paid;

  /// Null hides the button (checked in, or the new start has passed).
  final VoidCallback? onCantAttend;

  static const _ink = Color(0xFF4D431F);

  @override
  Widget build(BuildContext context) {
    final from = terms.previousStart, to = terms.previousEnd;
    if (!terms.rescheduled || from == null || to == null) {
      return const SizedBox.shrink();
    }
    TextStyle style({FontWeight? weight, TextDecoration? line}) => TextStyle(
      fontSize: 13,
      height: 1.45,
      color: _ink,
      fontWeight: weight,
      decoration: line,
    );
    return Semantics(
      container: true,
      label: 'Event rescheduled',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8E6),
          border: Border.all(color: const Color(0xFFD99A1C)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.update_rounded, size: 18, color: _ink),
                const SizedBox(width: 8),
                Text('Rescheduled', style: style(weight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Before: ${scheduleRange(from, to)}',
              style: style(line: TextDecoration.lineThrough),
            ),
            Text(
              'Now: ${scheduleRange(terms.start, terms.end)}',
              style: style(weight: FontWeight.w700),
            ),
            if (onCantAttend != null) ...[
              const SizedBox(height: 8),
              Text(
                'Your ticket is valid for the new date. If you can\'t attend, '
                '${paid ? 'you can get your ticket price back (the platform fee is not refunded)' : 'you can give up your place'}'
                ' until ${scheduleMoment(terms.cancelUntil)}.',
                style: style(),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: onCantAttend,
                style: OutlinedButton.styleFrom(
                  foregroundColor: CluvoTheme.error,
                  side: const BorderSide(color: CluvoTheme.error),
                ),
                child: const Text('Can\'t attend'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
