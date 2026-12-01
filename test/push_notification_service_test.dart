import 'package:flutter_test/flutter_test.dart';
import 'package:tigerbay_app/services/push_notification_service.dart';

void main() {
  group('PushNotificationService', () {
    test('gracefully no-ops when Firebase is not initialized', () async {
      await PushNotificationService.instance.initialize();
      await PushNotificationService.instance.syncTokenForCurrentUser();
      await PushNotificationService.instance.removeCurrentToken();
    });
  });
}
