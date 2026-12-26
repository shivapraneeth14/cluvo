import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/legal_content.dart';

void main() {
  final all = [
    ...privacyPolicySections,
    ...termsSections,
  ].map((section) => section.body).join('\n');

  test('legal text says 18+ everywhere', () {
    expect(all, contains('at least 18 years old'));
    expect(all, contains('aged 18 and older'));
    expect(all, isNot(matches(RegExp(r'\b13\b'))));
  });

  test('Chigzo policy decides refunds, not the organizer', () {
    expect(
      all,
      contains("not responsible for an organizer's decision to cancel"),
    );
    expect(all, contains('The platform fee is not refunded.'));
    expect(all, isNot(contains('set by the event organizer')));
  });

  test('no community transfer is promised, because none exists', () {
    expect(all + deletionPolicyText, isNot(contains('close or transfer')));
  });
}
