import 'package:flutter_test/flutter_test.dart';
import 'package:tigerbay_app/services/app_update_service.dart';

void main() {
  group('AppUpdateService - Version Comparison Unit Tests', () {
    test('Correctly identifies newer patch versions', () {
      expect(AppUpdateService.isVersionNewer('2.0.1', '2.0.0'), isTrue);
      expect(AppUpdateService.isVersionNewer('2.0.0', '2.0.1'), isFalse);
      expect(AppUpdateService.isVersionNewer('2.0.1', '2.0.1'), isFalse);
    });

    test('Correctly identifies newer minor versions', () {
      expect(AppUpdateService.isVersionNewer('2.1.0', '2.0.9'), isTrue);
      expect(AppUpdateService.isVersionNewer('2.0.9', '2.1.0'), isFalse);
      expect(AppUpdateService.isVersionNewer('2.5.0', '2.4.99'), isTrue);
    });

    test('Correctly identifies newer major versions', () {
      expect(AppUpdateService.isVersionNewer('3.0.0', '2.9.9'), isTrue);
      expect(AppUpdateService.isVersionNewer('2.9.9', '3.0.0'), isFalse);
    });

    test('Handles build codes and metadata properly (+113)', () {
      expect(AppUpdateService.isVersionNewer('2.0.1+114', '2.0.1+113'), isFalse);
      expect(AppUpdateService.isVersionNewer('2.0.2+114', '2.0.1+113'), isTrue);
      expect(AppUpdateService.isVersionNewer('2.0.1', '2.0.0+112'), isTrue);
    });

    test('Handles malformed or varying-length version strings gracefully', () {
      expect(AppUpdateService.isVersionNewer('2.0', '1.9.9'), isTrue);
      expect(AppUpdateService.isVersionNewer('2.0.0.1', '2.0.0'), isTrue);
      expect(AppUpdateService.isVersionNewer('invalid', '2.0.0'), isFalse);
    });
  });
}
