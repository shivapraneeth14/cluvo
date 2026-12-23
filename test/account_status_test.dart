import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/utils/account_status.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('classifyAccountStatus', () {
    test('keeps an active account signed in', () {
      expect(
        classifyAccountStatus({'suspended': false, 'deleted': false}, null),
        AccountStatus.active,
      );
    });

    test('signs out a suspended account', () {
      expect(
        classifyAccountStatus({'suspended': true, 'deleted': false}, null),
        AccountStatus.suspended,
      );
    });

    test('signs out when the token is expired (PGRST301)', () {
      expect(
        classifyAccountStatus(
          null,
          PostgrestException(message: 'JWT expired', code: 'PGRST301'),
        ),
        AccountStatus.expired,
      );
    });

    test('does nothing on a transient/network error', () {
      expect(
        classifyAccountStatus(
          null,
          PostgrestException(message: 'TypeError: Failed to fetch'),
        ),
        AccountStatus.unknown,
      );
    });

    test('does nothing when there is no row and no error', () {
      expect(classifyAccountStatus(null, null), AccountStatus.unknown);
    });
  });
}
