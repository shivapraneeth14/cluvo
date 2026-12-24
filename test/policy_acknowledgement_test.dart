import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/legal_content.dart';

String readSource(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: '$path must exist');
  return file.readAsStringSync();
}

void main() {
  group('Per-transaction policy acknowledgement', () {
    test('versions and policy text are explicit and readable', () {
      expect(transactionPolicyVersion, equals('2026-12-24'));
      expect(deletionPolicyVersion, equals('2026-11-20'));
      expect(cancellationPolicyText, contains('24 hours before the event starts'));
      expect(cancellationPolicyText, contains('cancel until the new start time'));
      expect(cancellationPolicyText, contains('platform fee is kept'));
      expect(cancellationPolicyText, contains('organizer cancels the event, the ticket price is refunded'));
      expect(cancellationPolicyText, isNot(contains('full amount back')));
      expect(deletionPolicyText, contains('30-day grace period'));
      expect(deletionPolicyText, contains('chigzo.app@gmail.com'));
    });

    test('pay and cancellation show the text, require a tick and send proof', () {
      final event = readSource('lib/screens/event_detail_screen.dart');

      expect(event, contains('cancellationPolicyText'));
      expect(event, contains('CheckboxListTile'));
      expect(event, contains("'policy_acknowledged': true"));
      expect(event, contains("'policy_version': transactionPolicyVersion"));
      expect(event, contains("'source': 'mobile'"));
      expect(event, contains('? () => Navigator.of(context).pop(true)'));
    });

    test('deletion shows the text, requires a tick and sends proof', () {
      final profile = readSource('lib/screens/profile_screen.dart');

      expect(profile, contains('deletionPolicyText'));
      expect(profile, contains('CheckboxListTile'));
      expect(profile, contains("'consent_accepted': true"));
      expect(profile, contains("'policy_version': deletionPolicyVersion"));
      expect(profile, contains("'source': 'mobile'"));
      expect(profile, contains('onPressed: _acknowledged'));
      expect(profile, contains('? () => Navigator.pop(context, true)'));
      expect(profile, contains(': null'));
    });

    test('keeping the account records the source only', () {
      final shell = readSource('lib/screens/main_shell.dart');

      expect(shell, contains("cancel-account-deletion"));
      expect(shell, contains("'source': 'mobile'"));
    });
  });
}
