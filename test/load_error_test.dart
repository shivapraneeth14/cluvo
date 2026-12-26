import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/utils/load_error.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('says to check the connection only when that is the cause', () {
    for (final error in <Object>[
      TimeoutException('slow'),
      'ClientException with SocketException: Failed host lookup',
    ]) {
      expect(loadErrorText(error), contains('Check your connection'));
    }
    expect(
      loadErrorText(const PostgrestException(message: 'secret', code: '42703')),
      'Something went wrong on our side. Please try again.',
    );
  });

  test('a missing row is not a failure', () {
    expect(
      isMissing(const PostgrestException(message: '', code: 'PGRST116')),
      isTrue,
    );
    expect(isMissing(TimeoutException('')), isFalse);
  });
}
