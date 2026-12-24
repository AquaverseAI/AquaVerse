import 'dart:io';

import 'package:aquaverse_farmer_app/features/pond/pond_screen.dart';
import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/core/preferences/app_preferences.dart';
import 'package:aquaverse_farmer_app/core/providers/providers.dart';
import 'package:aquaverse_farmer_app/core/session/session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens_test.dart' show server;
import 'support/app_harness.dart';
import 'support/fake_backend.dart';
import 'support/fixtures.dart';

void main() {
  setUpAll(loadFonts);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      final page = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      await tester.scrollUntilVisible(finder, 200, scrollable: page.last);
    }
    await tester.ensureVisible(finder.first);
    await tester.pump();
    await tester.tap(finder.first);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Lets reading and writing of real files finish.
  Future<void> files(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('first launch leads through the introduction to the first screen', (tester) async {
    final base = server(farmer);
    final app = await AppHarness.start(
      tester,
      hasOnboarded: false,
      onRequest: (r, body) => switch (r.path) {
        '/v1/auth/otp/verify' => (body! as Map)['otp'] == '123456'
            ? (
                200,
                {'access_token': 'a', 'refresh_token': 'r', 'expires_in': 3600, 'role': 'farmer'},
              )
            : (401, {'detail': 'Incorrect or expired code'}),
        _ => base(r, body),
      },
    );
    await app.settle();
    expect(app.location, '/onboarding/welcome');
    await tap(tester, find.text('Get started'));
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Continue'));
    expect(app.location, '/onboarding/role');
    await tap(tester, find.text('Continue'));
    expect(app.location, '/onboarding/role', reason: 'nothing chosen yet');
    await tap(tester, find.text('Farmer'));
    await tap(tester, find.text('Continue'));
    expect(app.location, '/login');

    await tester.enterText(find.byType(TextField), '12345');
    await tap(tester, find.text('Send code'));
    expect(app.location, '/login');
    expect(app.backend.sent('POST', '/v1/auth/otp/request'), isEmpty);

    await tester.enterText(find.byType(TextField), '90000 00101');
    await tap(tester, find.text('Send code'));
    expect(app.location, '/login/code');
    expect(
      (app.backend.sent('POST', '/v1/auth/otp/request').single.data as Map)['phone'],
      '+919000000101',
    );

    await tester.enterText(find.byType(TextField), '000000');
    await app.settle(const Duration(seconds: 1));
    expect(app.location, '/login/code');
    expect(app.container.read(sessionProvider).isSignedIn, isFalse);

    await tester.enterText(find.byType(TextField), '123456');
    await app.settle(const Duration(seconds: 2));
    expect(app.location, '/today');
    expect(find.text('Canal side pond'), findsWidgets);
    expect(app.container.read(onboardingFlagsProvider).hasOnboarded, isTrue);
    await app.close();
  });

  testWidgets('a returning farmer goes straight in, and sign-out leads to sign-in', (tester) async {
    final base = server(farmer);
    final app = await AppHarness.start(
      tester,
      signedInAs: farmer,
      onRequest: (r, b) => r.path == '/v1/auth/logout' ? (204, null) : base(r, b),
    );
    await app.settle();
    expect(app.location, '/today');
    expect(app.backend.sent('POST', '/v1/auth/otp/request'), isEmpty);

    await app.open('/settings', push: true);
    await tap(tester, find.text('Sign out'));
    await tap(tester, find.text('Sign out').last);
    await app.settle(const Duration(seconds: 1));
    expect(app.location, '/login');
    expect(app.backend.sent('POST', '/v1/auth/logout'), hasLength(1));
    expect(await app.db.select(app.db.records).get(), isEmpty);
    await app.close();
  });

  testWidgets('the home-screen widget follows sync and language, and is emptied on sign-out',
      (tester) async {
    final base = server(farmer);
    final app = await AppHarness.start(
      tester,
      signedInAs: farmer,
      onRequest: (r, b) => r.path == '/v1/auth/logout' ? (204, null) : base(r, b),
    );
    await app.settle();
    expect(app.widget.shown, contains('en'));

    await app.container.read(languageProvider.notifier).set('te');
    await app.settle(const Duration(seconds: 2));
    expect(app.widget.shown.last, 'te');

    app.container.read(signOutProvider)().ignore();
    await app.settle(const Duration(seconds: 2));
    expect(app.widget.shown.last, 'cleared');
    await app.close();
  });

  testWidgets('settings offers the widget and explains the battery saver', (tester) async {
    final app = await AppHarness.start(tester, signedInAs: farmer, onRequest: server(farmer));
    await app.settle();
    await app.open('/settings', push: true);
    expect(find.text('Alerts may come late'), findsOneWidget);
    await tap(tester, find.text('Show my pond on the home screen'));
    expect(app.widget.added, 1);
    await app.close();
  });

  testWidgets('a new language is saved on the server at once', (tester) async {
    final app = await AppHarness.start(tester, signedInAs: farmer, onRequest: server(farmer));
    await app.settle();
    await app.container.read(languageProvider.notifier).set('hi');
    await app.settle(const Duration(seconds: 1));
    expect(app.backend.sent('PATCH', '/v1/auth/me').last.data, {'preferred_language': 'hi'});
    await app.close();
  });

  testWidgets('no answer from the server is not shown as an empty farm', (tester) async {
    var online = false;
    final base = server(farmer);
    final app = await AppHarness.start(
      tester,
      signedInAs: farmer,
      onRequest: (r, b) => online ? base(r, b) : throw FakeBackend.offline,
    );
    await app.settle();
    expect(find.text('No pond yet'), findsNothing);
    expect(find.textContaining('Nothing has been downloaded yet'), findsWidgets);
    online = true;
    await tap(tester, find.text('Try again'));
    await app.settle(const Duration(seconds: 1));
    expect(find.text('Canal side pond'), findsWidgets);
    await app.close();
  });

  testWidgets("the pond tab is the farmer's one pond, with no way to add another", (tester) async {
    final app = await AppHarness.start(tester, signedInAs: farmer, onRequest: server(farmer));
    await app.settle();
    await app.open('/ponds');
    expect(find.byType(PondScreen), findsOneWidget);
    expect(find.text('Canal side pond'), findsWidgets);
    expect(find.text('Add pond'), findsNothing);
    await app.close();
  });

  testWidgets('the only thing a farmer sends is a photo, also from offline', (tester) async {
    final folder = Directory.systemTemp.createTempSync('photo');
    final shot = File('${folder.path}/shot.jpg')..writeAsBytesSync(File('test/fixtures/water.jpg').readAsBytesSync());
    final channels = tester.binding.defaultBinaryMessenger;
    const picker = MethodChannel('plugins.flutter.io/image_picker');
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    Map<Object?, Object?>? asked;
    channels.setMockMethodCallHandler(picker, (call) async {
      asked = call.arguments as Map;
      return shot.path;
    });
    channels.setMockMethodCallHandler(paths, (_) async => folder.path);
    addTearDown(() {
      channels
        ..setMockMethodCallHandler(picker, null)
        ..setMockMethodCallHandler(paths, null);
      folder.deleteSync(recursive: true);
    });

    final base = server(farmer);
    var online = true;
    final app = await AppHarness.start(
      tester,
      signedInAs: farmer,
      onRequest: (r, body) {
        if (!online) throw FakeBackend.offline;
        return switch (r.path) {
          '/v1/media/upload-url' => (
              200,
              {'media_id': (body! as Map)['id'], 'status': 'committed', 'upload_url': null},
            ),
          _ => base(r, body),
        };
      },
    );
    await app.settle();
    online = false;
    await app.open('/photo');
    expect(find.byType(TextField), findsNothing, reason: 'the sensors measure, not the farmer');
    expect(find.byType(ChoiceChip), findsNothing, reason: 'a farmer has one pond');
    await tap(tester, find.text('Take photo'));
    expect(asked?['source'], 0, reason: 'the camera: a photo from now, beside readings from now');
    final before = DateTime.now().toUtc();
    await tap(tester, find.text('Send photo'));
    await files(tester);
    await app.settle(const Duration(seconds: 1));
    expect(app.location, '/ponds/01', reason: 'the readings and the result are there');
    final waiting = await app.db.select(app.db.photoUploads).get();
    expect(waiting.single.pondId, '01');

    online = true;
    await app.open('/unsent', push: true);
    await tap(tester, find.text('Try again').first);
    await files(tester);
    await app.settle(const Duration(seconds: 1));
    expect(await app.db.select(app.db.photoUploads).get(), isEmpty);
    final sent = app.backend.sent('POST', '/v1/media/upload-url').last.data as Map;
    expect(DateTime.parse(sent['taken_at'] as String).isAfter(before), isFalse);
    await app.close();
  });

  testWidgets('readings waiting from an earlier version are shown and sent', (tester) async {
    final base = server(farmer, page: ownFarm('02'));
    var online = false;
    final app = await AppHarness.start(
      tester,
      signedInAs: farmer,
      onRequest: (r, body) => switch (r.path) {
        '/v1/logs' when r.method == 'POST' => online
            ? (201, {...body! as Map<String, dynamic>, 'id': 'srv-1', 'source': 'manual'})
            : throw FakeBackend.offline,
        _ => base(r, body),
      },
    );
    await app.settle();
    await app.container.read(farmStoreProvider).addReading(
      pondId: '02',
      at: DateTime.now(),
      values: {'dissolved_oxygen_mgl': 3.1},
    );
    await app.settle(const Duration(seconds: 1));
    await app.open('/ponds/02');
    expect(find.text('3.1 mg/L'), findsWidgets, reason: 'own readings count at once');
    expect(find.text('Watch'), findsWidgets);
    expect(find.textContaining('Below the 4 mg/L limit'), findsOneWidget);

    await app.open('/unsent', push: true);
    expect(find.textContaining('North pond'), findsOneWidget);
    await app.picture('flows/unsent');
    online = true;
    await tap(tester, find.text('Try again'));
    await app.settle(const Duration(seconds: 1));
    expect(await app.db.outboxItems(), isEmpty);
    expect(app.backend.sent('POST', '/v1/logs').last.data, containsPair('dissolved_oxygen_mgl', 3.1));
    expect(find.text('Everything has been sent'), findsOneWidget);
    await app.close();
  });

  testWidgets('the assistant answers, and answers from the phone when offline', (tester) async {
    final base = server(farmer);
    var online = true;
    final app = await AppHarness.start(
      tester,
      signedInAs: farmer,
      onRequest: (r, b) => online ? base(r, b) : throw FakeBackend.offline,
    );
    await app.settle();
    await app.open('/ask');
    await tap(tester, find.text('Is the oxygen safe tonight?'));
    await app.settle(const Duration(seconds: 1));
    expect(find.textContaining('Run the aerators now'), findsOneWidget);
    final first = app.backend.sent('POST', '/v1/chat').single.data as Map;
    expect(first['message'], 'Is the oxygen safe tonight?');

    expect(first['history'], isEmpty);

    await tester.enterText(find.byType(TextField), 'And tomorrow?');
    await tester.pump();
    await tap(tester, find.byTooltip('Ask'));
    await app.settle(const Duration(seconds: 1));
    final second = app.backend.sent('POST', '/v1/chat').last.data as Map;
    expect((second['history'] as List).map((t) => (t as Map)['role']), ['user', 'assistant']);

    online = false;
    await tester.enterText(find.byType(TextField), 'my shrimp are dying');
    await tester.pump();
    await tap(tester, find.byTooltip('Ask'));
    await app.settle(const Duration(seconds: 1));
    await app.picture('flows/ask');
    expect(find.textContaining('Answered on this phone'), findsOneWidget);
    await app.close();
  });

  testWidgets('an officer completes a visit', (tester) async {
    final base = server(officer);
    final app = await AppHarness.start(
      tester,
      signedInAs: officer,
      onRequest: (r, body) => r.method == 'PATCH'
          ? (
              200,
              {
                'id': 'v2',
                'pond_id': '03',
                'scheduled_for': '2026-12-20T03:00:00Z',
                'updated_at': '2026-12-23T03:00:00Z',
                ...body! as Map<String, dynamic>,
              },
            )
          : base(r, body),
    );
    await app.settle();
    await app.open('/officer/visits');
    await tap(tester, find.text('Complete visit'));
    final save = find.widgetWithText(FilledButton, 'Complete visit').last;
    await tester.tap(save);
    await tester.pump();
    expect(app.backend.requests.where((r) => r.method == 'PATCH'), isEmpty);
    await tester.enterText(find.byType(TextFormField).first, 'Aerator belt was loose');
    await tester.tap(save);
    await app.settle(const Duration(seconds: 1));
    final sent = app.backend.requests.where((r) => r.method == 'PATCH').single;
    expect(sent.path, '/v1/visits/v2');
    expect(sent.data, containsPair('observations', 'Aerator belt was loose'));
    expect(find.text('Overdue'), findsNothing);
    await app.close();
  });

  testWidgets('entries left from the earlier version are not hidden', (tester) async {
    final app = await AppHarness.start(tester, signedInAs: farmer, onRequest: server(farmer));
    await app.settle();
    await app.open('/unsent');
    expect(find.text('Everything has been sent'), findsOneWidget);
    app.container.read(legacyEntriesLeftProvider.notifier).state = 3;
    await tester.pump();
    expect(find.text('Everything has been sent'), findsNothing);
    expect(find.textContaining('not sent: 3.'), findsOneWidget);
    await app.open('/settings');
    expect(find.text('3 from the earlier version, not sent'), findsOneWidget);
    expect(find.textContaining('waiting to send'), findsNothing);
    await app.close();
  });

  testWidgets('an account without an app role sees no farm data', (tester) async {
    const admin = UserProfile(
      sub: 'u9',
      role: 'admin',
      preferredLanguage: 'en',
      profileComplete: true,
    );
    final app = await AppHarness.start(tester, signedInAs: admin, onRequest: server(admin));
    await app.settle();
    expect(app.location, '/restricted');
    await app.open('/officer/overview');
    expect(app.location, '/restricted');
    expect(app.backend.sent('GET', '/v1/sync'), isEmpty);
    await app.close();
  });
}
