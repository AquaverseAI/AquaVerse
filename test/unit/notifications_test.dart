import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/core/network/api_client.dart';
import 'package:aquaverse_farmer_app/core/notifications/local_notifications.dart';
import 'package:aquaverse_farmer_app/core/notifications/push.dart';
import 'package:aquaverse_farmer_app/core/providers/providers.dart';
import 'package:aquaverse_farmer_app/core/providers/shared_preferences_provider.dart';
import 'package:aquaverse_farmer_app/core/session/session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_backend.dart';

class _PushWithToken extends Push {
  _PushWithToken(super.ref);

  @override
  Future<String?> token() async => 'token';
}

class _SignedIn extends SessionController {
  @override
  SessionState build() => const SessionState(
        SessionStage.signedIn,
        user: UserProfile(sub: 'me', role: 'farmer'),
      );
}

AppNotification note(String id, {String? severity, bool pushed = false}) => AppNotification(
      id: id,
      kind: 'alert',
      title: id,
      body: '',
      severity: severity,
      createdAt: DateTime.utc(2026, 12, 22),
      pushedAt: pushed ? DateTime.utc(2026, 12, 22) : null,
    );

void main() {
  List<String> shown(List<AppNotification> notes, {bool pushWorks = false}) =>
      [for (final n in notificationsToShow(notes, pushWorks: pushWorks)) n.id];

  test('a critical alert is shown however many others arrived before it', () {
    final many = [for (var i = 0; i < 9; i++) note('n$i')];
    final critical = [for (var i = 0; i < 7; i++) note('c$i', severity: 'critical')];
    expect(shown([...many, ...critical]), [
      for (final c in critical) c.id,
      'n0', 'n1', 'n2', 'n3', 'n4', //
    ]);
  });

  test('with working push, only what the server could not push is shown', () {
    final notes = [note('pushed', pushed: true), note('waiting')];
    expect(shown(notes, pushWorks: true), ['waiting']);
    expect(shown(notes), ['pushed', 'waiting']);
  });

  for (final (name, status, expected) in [('accepted', 204, true), ('refused', 500, false)]) {
    test('push counts as working only once its registration is $name', () async {
      SharedPreferences.setMockInitialValues({Push.activeKey: !expected});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        sessionProvider.overrideWith(_SignedIn.new),
        apiClientProvider.overrideWithValue(ApiClient(FakeBackend((_, _) => (status, null)).dio())),
        pushProvider.overrideWith(_PushWithToken.new),
      ]);
      addTearDown(container.dispose);
      await container.read(pushProvider).register();
      expect(prefs.getBool(Push.activeKey), expected);
    });
  }
}
