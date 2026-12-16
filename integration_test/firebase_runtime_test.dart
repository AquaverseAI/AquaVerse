import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:aquaverse_farmer_app/core/notifications/android_notifications.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'configured Firebase initializes and obtains Android registration',
    (tester) async {
      await tester.runAsync(() async {
        final notifications = AndroidNotifications();
        await notifications.initialize(() {});
        expect(notifications.ready, isTrue);
        expect(Firebase.app().options.projectId, 'aquaverse-edba3');
        final token = await FirebaseMessaging.instance.getToken().timeout(
          const Duration(seconds: 25),
        );
        expect(token, isNotNull);
        await notifications.dispose();
      });
    },
  );
}
