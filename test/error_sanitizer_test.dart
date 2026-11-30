import 'package:flutter_test/flutter_test.dart';
import 'package:tigerbay_app/core/utils/error_sanitizer.dart';

void main() {
  group('ErrorSanitizer', () {
    test('masks obfuscated GMS DEVELOPER_ERROR code 10 for Google Sign-In', () {
      final result = ErrorSanitizer.format(
        'PlatformException(sign_in_failed, com.google.android.gms.common.api.b: 10: , null, null)',
      );
      expect(result, isNot(contains('PlatformException')));
      expect(result, isNot(contains('api.b: 10')));
      expect(result, contains('Google Sign-In'));
    });

    test('suppresses user cancellation error code 12501', () {
      final result = ErrorSanitizer.format(
        'PlatformException(sign_in_canceled, com.google.android.gms.common.api.b: 12501: , null, null)',
      );
      expect(result, isEmpty);
    });

    test('never leaks raw PlatformException strings', () {
      final result = ErrorSanitizer.format(
        'PlatformException(unknown_code, unexpected internal detail, null, null)',
      );
      expect(result, isNot(contains('PlatformException')));
    });
  });
}
