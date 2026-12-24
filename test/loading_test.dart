import 'dart:async';

import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/shared/widgets/loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';
import 'support/fixtures.dart';

(int, Object?) Function(Object request, Object? body) _server(Map<String, dynamic> data) =>
    (request, _) => switch ((request as dynamic).path as String) {
          '/v1/sync' => (200, data),
          final path when path.endsWith('/photos') => (200, <Object>[]),
          _ => (404, {'detail': 'not scripted'}),
        };

void main() {
  setUpAll(loadFonts);

  /// The person has just signed in on this phone and the connection is slow.
  Future<AppHarness> waiting(
    WidgetTester tester,
    UserProfile user, {
    bool dark = false,
  }) async {
    final app = await AppHarness.start(
      tester,
      signedInAs: user,
      dark: dark,
      onRequest: _server(user == farmer ? ownFarm() : farm()),
    );
    app.backend.hold = Completer();
    await app.settle(const Duration(seconds: 2));
    return app;
  }

  for (final (user, paths) in [
    (farmer, ['/today', '/ponds', '/photo', '/crop', '/alerts', '/notifications']),
    (officer, ['/officer/overview', '/officer/farms', '/officer/triage', '/officer/visits', '/alerts']),
  ]) {
    testWidgets('a ${user.role} sees what is loading, not an empty farm', (tester) async {
      final app = await waiting(tester, user);
      for (final path in paths) {
        await app.open(path);
        expect(find.byType(Loading), findsWidgets, reason: path);
        for (final empty in ['No pond yet', 'No open alerts', 'No notifications', 'No visits']) {
          expect(find.textContaining(empty), findsNothing, reason: '$path: $empty');
        }
        expect(tester.takeException(), isNull, reason: path);
        await app.picture('loading${path.replaceAll('/', '-')}');
      }
      app.backend.hold!.complete();
      await app.settle(const Duration(seconds: 2));
      for (final path in paths) {
        await app.open(path);
        expect(find.byType(Loading), findsNothing, reason: path);
      }
      await app.close();
    });
  }

  testWidgets('placeholders fit in the dark and with large text', (tester) async {
    final app = await waiting(tester, farmer, dark: true);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await app.open('/today');
    expect(tester.takeException(), isNull);
    await app.picture('loading-dark');
    await app.close();
  });

  testWidgets('a pond page opens with the forecast and photos seen last time', (tester) async {
    final app = await AppHarness.start(
      tester,
      signedInAs: farmer,
      onRequest: (r, _) => switch (r.path) {
        '/v1/sync' => (200, ownFarm()),
        '/v1/ponds/01/forecast/do' => (
            200,
            {
              'points': [
                {
                  'forecasted_at':
                      DateTime.now().add(const Duration(hours: 6)).toUtc().toIso8601String(),
                  'p10': 1.7,
                  'p50': 2.4,
                  'p90': 3.3,
                },
              ],
              'uncertainty_note': '',
            },
          ),
        final path when path.endsWith('/photos') => (200, <Object>[]),
        _ => (404, {'detail': 'not scripted'}),
      },
    );
    await app.settle();
    await app.open('/ponds');
    await tester.scrollUntilVisible(find.textContaining('1.7 to'), 300,
        scrollable: find.byType(Scrollable).last);
    await app.open('/crop');

    app.backend.hold = Completer();
    await app.open('/ponds/01', push: true);
    await tester.scrollUntilVisible(find.textContaining('1.7 to'), 300,
        scrollable: find.byType(Scrollable).last);
    expect(find.byType(Loading), findsNothing);
    app.backend.hold!.complete();
    await app.settle(const Duration(seconds: 1));
    await app.close();
  });

  testWidgets('returning farmers are not kept waiting by the opening', (tester) async {
    final app = await AppHarness.start(tester, signedInAs: farmer, onRequest: _server(ownFarm()));
    await app.settle(const Duration(milliseconds: 750));
    expect(app.location, '/today');
    await app.settle(const Duration(seconds: 1));
    await app.close();
  });

  testWidgets('tabs can be felt', (tester) async {
    final felt = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final app = await AppHarness.start(tester, signedInAs: farmer, onRequest: _server(ownFarm()));
    await app.settle(const Duration(seconds: 2));
    await tester.tap(find.byIcon(Icons.set_meal_outlined));
    await app.settle(const Duration(milliseconds: 500));
    expect(app.location, '/crop');
    expect(felt, ['HapticFeedbackType.selectionClick']);
    await app.close();
  });
}
