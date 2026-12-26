import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app.dart';

void main() {
  test('a signed-out person never stays on the loading route', () {
    expect(signedOutRedirect('/splash'), '/login');
    expect(signedOutRedirect('/profile'), '/login');
    expect(signedOutRedirect('/login'), isNull);
    expect(signedOutRedirect('/signup'), isNull);
  });
}
