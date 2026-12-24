import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import '../providers/shared_preferences_provider.dart';
import '../session/session.dart';
import '../sync/sync_controller.dart';
import 'local_notifications.dart';

final localNotificationsProvider = Provider<LocalNotifications>((_) => LocalNotifications());

/// Firebase push. Null messaging means this build has no Firebase project
/// (google-services.json); alerts then arrive through background sync.
class Push {
  Push(this._ref);

  /// True only while the server holds this phone's token for the signed-in
  /// account. Otherwise the background sync shows alerts itself.
  static const activeKey = 'push_active';

  final Ref _ref;
  FirebaseMessaging? _messaging;

  bool get isAvailable => _messaging != null;

  Future<void> start({
    required void Function(String pondId) onOpen,
    required BackgroundMessageHandler onBackground,
  }) async {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(onBackground);
      _messaging = FirebaseMessaging.instance;
    } on Object catch (e) {
      _ref.read(reportProvider)('push is not set up in this build', e);
    }
    final messaging = _messaging;
    if (messaging == null) return _setActive(false);
    void open(RemoteMessage message) => onOpen('${message.data['pond_id'] ?? ''}');
    // While the app is open the record is fetched, stored and shown by sync.
    FirebaseMessaging.onMessage.listen((_) => _ref.read(syncProvider.notifier).syncNow());
    FirebaseMessaging.onMessageOpenedApp.listen(open);
    messaging.onTokenRefresh.listen((_) => register());
    final opened = await messaging.getInitialMessage();
    if (opened != null) open(opened);
  }

  Future<void> _setActive(bool value) =>
      _ref.read(sharedPreferencesProvider).setBool(activeKey, value);

  Future<String?> token() async {
    try {
      return await _messaging?.getToken();
    } on Object catch (e) {
      _ref.read(reportProvider)('no push token', e);
      return null;
    }
  }

  /// Links this phone to the signed-in account.
  Future<void> register() async {
    if (!_ref.read(sessionProvider).isSignedIn) return _setActive(false);
    final value = await token();
    if (value == null) return _setActive(false);
    try {
      await _ref
          .read(apiClientProvider)
          .registerDevice({'token': value, 'platform': Platform.isIOS ? 'ios' : 'android'});
      await _setActive(true);
    } on Object catch (e) {
      // Tried again at the next start.
      await _setActive(false);
      _ref.read(reportProvider)('push registration failed', e);
    }
  }
}

final pushProvider = Provider<Push>(Push.new);
