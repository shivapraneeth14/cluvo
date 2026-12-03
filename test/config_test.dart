import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/config.dart';

Map<String, String> base({Map<String, String> overrides = const {}}) {
  return {
    'APP_ENV': 'development',
    'SUPABASE_URL': 'https://devref.supabase.co',
    'SUPABASE_ANON_KEY': 'anon',
    'SUPABASE_PROJECT_REF_DEV': 'devref',
    'SUPABASE_PROJECT_REF_PROD': 'prodref',
    'CLOUDINARY_CLOUD_NAME': 'cloud',
    'CLOUDINARY_UPLOAD_PRESET': 'preset',
    'RAZORPAY_KEY_ID': 'rzp_test_123',
    ...overrides,
  };
}

void main() {
  group('AppConfig validation', () {
    test('fails when required config is missing', () {
      expect(
        () => AppConfig.validateValues(base(overrides: {'SUPABASE_URL': ''})),
        throwsA(isA<StateError>()),
      );
      expect(
        () => AppConfig.validateValues(base(overrides: {'CLOUDINARY_CLOUD_NAME': ''})),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects malformed supabase URL and unknown env', () {
      expect(
        () => AppConfig.validateValues(base(overrides: {'SUPABASE_URL': 'https://example.com'})),
        throwsA(isA<StateError>()),
      );
      expect(
        () => AppConfig.validateValues(base(overrides: {'APP_ENV': 'prod'})),
        throwsA(isA<StateError>()),
      );
    });

    test('supports legacy mode for backward compatibility when selector absent', () {
      AppConfig.validateValues({
        'APP_ENV': '',
        'SUPABASE_URL': 'https://devref.supabase.co',
        'SUPABASE_ANON_KEY': 'anon',
        'CLOUDINARY_CLOUD_NAME': 'cloud',
        'CLOUDINARY_UPLOAD_PRESET': 'preset',
        'RAZORPAY_KEY_ID': '',
      });
    });

    test('validates supabase project identity when env active', () {
      AppConfig.validateValues(base());
      expect(
        () => AppConfig.validateValues(base(overrides: {
          'APP_ENV': 'production',
          'SUPABASE_URL': 'https://devref.supabase.co',
          'RAZORPAY_KEY_ID': 'rzp_live_123',
        })),
        throwsA(isA<StateError>()),
      );
    });

    test('validates razorpay mode against selected environment when present', () {
      expect(
        () => AppConfig.validateValues(base(overrides: {
          'APP_ENV': 'production',
          'SUPABASE_URL': 'https://prodref.supabase.co',
          'RAZORPAY_KEY_ID': 'rzp_test_123',
        })),
        throwsA(isA<StateError>()),
      );
      expect(
        () => AppConfig.validateValues(base(overrides: {
          'APP_ENV': 'development',
          'RAZORPAY_KEY_ID': 'rzp_live_123',
        })),
        throwsA(isA<StateError>()),
      );
    });

    test('preserves optional Razorpay key', () {
      AppConfig.validateValues(base(overrides: {'RAZORPAY_KEY_ID': ''}));
      AppConfig.validateValues(base(overrides: {
        'APP_ENV': 'production',
        'SUPABASE_URL': 'https://prodref.supabase.co',
        'SUPABASE_PROJECT_REF_PROD': 'prodref',
        'RAZORPAY_KEY_ID': '',
      }));
    });

    test('fails closed when expected ref missing in active mode', () {
      expect(
        () => AppConfig.validateValues(base(overrides: {'SUPABASE_PROJECT_REF_DEV': ''})),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects identical dev/prod expected refs in active mode', () {
      expect(
        () => AppConfig.validateValues(base(overrides: {
          'SUPABASE_PROJECT_REF_DEV': 'same',
          'SUPABASE_PROJECT_REF_PROD': 'same',
        })),
        throwsA(isA<StateError>()),
      );
    });

    test('preserves share URL helper behavior', () {
      expect(appDeepLinkBase, 'chigzo://');
      expect(buildShareUrl('events', 'abc'), 'chigzo://events/abc');
    });
  });
}
