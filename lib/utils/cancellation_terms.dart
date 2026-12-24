import '../utils.dart';

/// Answer of `my_cancellation_terms`: the server decides until when a booking
/// may be cancelled (24 hours before the start, or the new start when the event
/// was rescheduled after this booking).
class CancellationTerms {
  const CancellationTerms({
    required this.rescheduled,
    required this.cancelUntil,
    required this.start,
    required this.end,
    this.previousStart,
    this.previousEnd,
  });

  final bool rescheduled;
  final DateTime cancelUntil;
  final DateTime start;
  final DateTime end;
  final DateTime? previousStart;
  final DateTime? previousEnd;

  static CancellationTerms? parse(Object? raw) {
    if (raw is! Map) return null;
    DateTime? at(String key) => DateTime.tryParse('${raw[key]}');
    final until = at('cancel_until'), start = at('start'), end = at('end');
    if (until == null || start == null || end == null) return null;
    return CancellationTerms(
      rescheduled: raw['rescheduled'] == true,
      cancelUntil: until,
      start: start,
      end: end,
      previousStart: at('previous_start'),
      previousEnd: at('previous_end'),
    );
  }
}

/// Without an answer from the server the ordinary 24 hours apply.
bool cancellationIsClosed(
  CancellationTerms? terms,
  DateTime? eventStart,
  DateTime now,
) {
  final until =
      terms?.cancelUntil ?? eventStart?.subtract(const Duration(hours: 24));
  return until != null && !now.isBefore(until);
}

String scheduleMoment(DateTime at) => formatDayDate(at.toIso8601String());

String scheduleRange(DateTime start, DateTime end) =>
    '${scheduleMoment(start)} – ${scheduleMoment(end)}';
