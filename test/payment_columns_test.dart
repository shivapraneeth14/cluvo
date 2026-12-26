import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/providers/activity_provider.dart';

void main() {
  test('payments are never read with *, which the server refuses', () {
    final wildcard = RegExp(
      r"from\('(payments|payment_refund_history)'\)\s*"
      r"\.select\(\s*(\)|'\s*\*)",
    );
    final embedded = RegExp(r'(payments|payment_refund_history)(!\w+)?\(\s*\*');
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          if (file.readAsStringSync() case final code
              when wildcard.hasMatch(code) || embedded.hasMatch(code))
            file.path,
    ];
    expect(offenders, isEmpty);
  });

  test("Chigzo's own coupon cost is not requested", () {
    expect(paymentColumns, isNot(contains('platform_coupon_cost')));
    expect(refundHistoryColumns, isNot(contains('platform_coupon_cost')));
  });
}
