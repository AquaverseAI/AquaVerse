import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('real FCM message reaches this isolated emulator', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      final received = FirebaseMessaging.onMessage
          .firstWhere((m) => m.data['kind'] == 'aquaverse_runtime_test')
          .timeout(const Duration(seconds: 40));
      final token = await messaging.getToken();
      expect(token, isNotNull);
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/fcm-runtime-token.tmp');
      try {
        await file.writeAsString(token!);
        final message = await received;
        expect(message.data['kind'], 'aquaverse_runtime_test');
      } finally {
        if (await file.exists()) await file.delete();
      }
    });
  });
}
