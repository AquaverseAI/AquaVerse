import 'dart:ui';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../database/database.dart';
import '../network/api_client.dart';
import '../notifications/local_notifications.dart';
import '../notifications/push.dart';
import '../providers/providers.dart';
import '../storage/onboarding_flag_store.dart';
import '../storage/secure_token_storage.dart';
import '../widget/pond_widget.dart';
import 'sync_engine.dart';

const _task = 'aquaverse.sync';

/// Sends queued entries and fetches alerts while the app is closed. Android
/// runs it about every 15 minutes, less often to save battery.
Future<void> scheduleBackgroundSync() async {
  await Workmanager().initialize(_runInBackground);
  await Workmanager().registerPeriodicTask(
    _task,
    _task,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}

Future<void> cancelBackgroundSync() => Workmanager().cancelByUniqueName(_task);

@pragma('vm:entry-point')
void _runInBackground() {
  Workmanager().executeTask((_, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    await syncOnce();
    // Also when the server was not reached: asking Android to retry doubles the
    // wait each time, up to 5 hours, and no alert would arrive in between. The
    // next regular run is the retry.
    return true;
  });
}

/// One check without the app: sends, fetches, shows new alerts and redraws the
/// home-screen widget. Also run when a push arrives.
Future<void> syncOnce() async {
  const storage = SecureTokenStorage(FlutterSecureStorage());
  final prefs = await SharedPreferences.getInstance();
  final language = OnboardingFlagStore(prefs).selectedLanguage;
  const widget = PondWidget();
  final profile = (await storage.read())?.profile;
  if (profile == null) return widget.clear(language);
  final db = AppDatabase(profile.sub);
  try {
    final dio = createDio(storage);
    final outcome = await SyncEngine(
      db: db,
      api: ApiClient(dio),
      dio: dio,
      uploadDio: createUploadDio(),
    ).run();
    final toShow = notificationsToShow(
      outcome.newNotifications,
      pushWorks: prefs.getBool(Push.activeKey) ?? false,
    );
    if (toShow.isNotEmpty) {
      final notifications = LocalNotifications();
      await notifications.start();
      for (final note in toShow) {
        await notifications.show(note);
      }
    }
    // After the alerts, which matter more. Also without an answer from the
    // server: old readings must stop counting as the present.
    await widget.show(db, language);
  } finally {
    await db.close();
  }
}

/// Firebase starts this when a push arrives while the app is not in front.
/// Android has shown the alert by then; this brings the readings behind it.
@pragma('vm:entry-point')
Future<void> onBackgroundPush(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await syncOnce();
}
