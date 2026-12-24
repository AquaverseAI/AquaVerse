import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/models.dart';

/// Which of the notifications a sync brought in this phone should show, most
/// urgent first. [pushWorks] is whether pushes reach this phone; even then, one
/// the server could not push yet has to be shown here.
///
/// Every critical one is shown. The rest are limited so that a phone that was
/// offline for days does not fill up; all of them stay in the inbox.
List<AppNotification> notificationsToShow(
  Iterable<AppNotification> arrived, {
  required bool pushWorks,
}) {
  final due = arrived.where((n) => !pushWorks || n.pushedAt == null);
  bool isUrgent(AppNotification n) => n.severity == 'critical';
  return [
    ...due.where(isUrgent),
    ...due.where((n) => !isUrgent(n)).take(5),
  ];
}

/// Shows notifications on the phone. Used by the app and by the background
/// sync, which runs without it.
class LocalNotifications {
  final _plugin = FlutterLocalNotificationsPlugin();

  /// The channel ids the server names in its pushes (app/alerts/notify.py).
  static const _alerts = AndroidNotificationChannel(
    'critical_alerts',
    'Urgent pond alerts',
    description: 'A reading is past a safe limit',
    importance: Importance.max,
  );
  static const _updates = AndroidNotificationChannel(
    'farm_updates',
    'Farm updates',
    description: 'Other alerts, visits, tasks and advice',
  );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// [onOpen] receives the pond id of a tapped notification, or ''.
  Future<void> start({void Function(String pondId)? onOpen}) async {
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => onOpen?.call(r.payload ?? ''),
    );
    await _android?.createNotificationChannel(_alerts);
    await _android?.createNotificationChannel(_updates);
    if (onOpen != null) {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        onOpen(launch!.notificationResponse?.payload ?? '');
      }
    }
  }

  Future<bool> isAllowed() async => await _android?.areNotificationsEnabled() ?? false;

  Future<bool> askPermission() async =>
      await _android?.requestNotificationsPermission() ??
      await _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true) ??
      false;

  Future<void> show(AppNotification note) {
    final urgent = note.severity == 'critical';
    final channel = urgent ? _alerts : _updates;
    return _plugin.show(
      // Android identifies it by the tag. Firebase uses the same tag with id 0,
      // so a push and our own copy replace each other.
      defaultTargetPlatform == TargetPlatform.android ? 0 : note.id.hashCode & 0x7fffffff,
      note.title,
      note.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          tag: note.id,
          // A copy that replaces a push does not ring a second time.
          onlyAlertOnce: true,
          importance: channel.importance,
          priority: urgent ? Priority.max : Priority.defaultPriority,
          styleInformation: BigTextStyleInformation(note.body),
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: note.pondId ?? '',
    );
  }
}
