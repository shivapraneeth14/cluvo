import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/config.dart';
import 'package:mobile/services/deep_link_service.dart';

void main() {
  group('buildShareUrl', () {
    test('uses https base URL and trims trailing slashes', () {
      expect(
        buildShareUrl('events', 'abc', baseUrl: 'https://chigzo.com'),
        'https://chigzo.com/events/abc',
      );
      expect(
        buildShareUrl('communities', 'c1', baseUrl: 'https://chigzo.com///'),
        'https://chigzo.com/communities/c1',
      );
    });

    test('falls back to the legacy scheme when no base is configured', () {
      expect(
        buildShareUrl('events', 'abc', baseUrl: ''),
        '$appDeepLinkBase/events/abc'.replaceFirst('chigzo:///', 'chigzo://'),
      );
    });
  });

  group('DeepLinkService.routeFor', () {
    test('accepts https event and community links on chigzo.com', () {
      expect(
        DeepLinkService.routeFor(Uri.parse('https://chigzo.com/events/e1')),
        '/events/e1',
      );
      expect(
        DeepLinkService.routeFor(
          Uri.parse('https://www.chigzo.com/communities/c1?ref=share'),
        ),
        '/communities/c1',
      );
    });

    test('accepts legacy chigzo:// links', () {
      expect(
        DeepLinkService.routeFor(Uri.parse('chigzo://events/e1')),
        '/events/e1',
      );
      expect(
        DeepLinkService.routeFor(Uri.parse('chigzo://communities/c1')),
        '/communities/c1',
      );
    });

    test('rejects unrelated hosts, schemes and paths', () {
      expect(
        DeepLinkService.routeFor(Uri.parse('https://evil.example/events/e1')),
        isNull,
      );
      expect(
        DeepLinkService.routeFor(Uri.parse('https://chigzo.com/profile')),
        isNull,
      );
      expect(
        DeepLinkService.routeFor(Uri.parse('chigzo://profile/users')),
        isNull,
      );
    });
  });
}
