import 'dart:convert';

import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/core/sync/sync_controller.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';
import 'support/fake_backend.dart';
import 'support/fixtures.dart';

Reply Function(RequestOptions, Object?) server(UserProfile? user, {Map<String, dynamic>? page}) {
  final data = page ?? (user?.role == farmer.role ? ownFarm() : farm());
  return (request, body) => switch (request.path) {
        '/v1/auth/me' => (200, jsonDecode(jsonEncode(user!.toJson()))),
        '/v1/sync' => (200, data),
        '/v1/logs' => (200, {'items': data['logs'], 'next_cursor': null}),
        '/v1/auth/otp/request' => (
            200,
            {'request_id': 'r1', 'expires_in_seconds': 300, 'resend_after_seconds': 30},
          ),
        _ when request.path.endsWith('/forecast/do') => (
            200,
            {
              'points': [
                for (var h = 1; h < 24; h++)
                  {
                    'forecasted_at':
                        DateTime.now().add(Duration(hours: h)).toUtc().toIso8601String(),
                    'p10': 2.1 + (h % 7) / 5,
                    'p50': 3.0 + (h % 7) / 5,
                    'p90': 4.2 + (h % 7) / 5,
                  },
              ],
              'uncertainty_note': '',
            },
          ),
        _ when request.path.endsWith('/photos') => (
            200,
            [
              {
                'media_id': 'm1',
                'pond_id': '01',
                'taken_at': DateTime.now().toUtc().toIso8601String(),
                'url': 'http://photos.invalid/m1',
                'url_expires_at': DateTime.now().toUtc().toIso8601String(),
                'readings': {
                  'ph': {
                    'value': 7.9,
                    'recorded_at': DateTime.now().toUtc().toIso8601String(),
                    'source': 'sensor',
                  },
                },
              },
            ],
          ),
        '/v1/chat' => (
            200,
            {
              'answer': 'Canal side pond: oxygen 2.9 mg/L, 20 minutes ago. Run the aerators now.',
              'topic': 'oxygen',
              'facts': <Object>[],
              'missing': ['ammonia_nh3_mgl'],
              'contact_officer': true,
              'composed_by': 'records',
            },
          ),
        _ => (404, {'detail': 'not scripted: ${request.path}'}),
      };
}

const farmerScreens = {
  'today': '/today',
  'ponds': '/ponds',
  'photo': '/photo',
  'ask': '/ask',
  'crop': '/crop',
  'pond': '/ponds/01',
  'alerts': '/alerts',
  'notifications': '/notifications',
  'settings': '/settings',
  'unsent': '/unsent',
  'help': '/help',
};
const officerScreens = {
  'overview': '/officer/overview',
  'farms': '/officer/farms',
  'triage': '/officer/triage',
  'visits': '/officer/visits',
  'assistant': '/officer/assistant',
  'farm-pond': '/officer/farms/01',
};
const introScreens = {
  'welcome': '/onboarding/welcome',
  'language': '/onboarding/language',
  'about': '/onboarding/about',
  'role': '/onboarding/role',
  'login': '/login',
};

/// Screens without farm data of their own.
const withoutPond = {'ask', 'assistant', 'settings', 'unsent', 'help', 'welcome', 'language', 'about', 'role', 'login'};

/// Scrolls through the whole page, so parts below the fold are laid out too.
/// Returns whether [text] was on any part of it.
Future<bool> scrollThrough(WidgetTester tester, String text) async {
  bool shows() => find.textContaining(text).evaluate().isNotEmpty;
  var seen = shows();
  final lists = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  if (lists.evaluate().isEmpty) return seen;
  final position = tester.state<ScrollableState>(lists.first).position;
  for (var i = 0; i < 40 && position.pixels < position.maxScrollExtent; i++) {
    position.jumpTo((position.pixels + 500).clamp(0, position.maxScrollExtent));
    await tester.pump(const Duration(milliseconds: 50));
    seen |= shows();
  }
  return seen;
}

void main() {
  setUpAll(loadFonts);

  // An overflow or a missing translation fails the test on its own.
  for (final (language, dark, scale) in const [
    ('en', false, 1.0),
    ('ta', false, 1.0),
    ('ta', true, 2.0),
    ('te', true, 1.3),
    ('hi', false, 2.0),
  ]) {
    final look = '$language-${dark ? 'dark' : 'light'}-${scale}x';
    for (final (kind, user, screens) in [
      ('intro', null, introScreens),
      ('farmer', farmer, farmerScreens),
      ('officer', officer, officerScreens),
    ]) {
      testWidgets('$kind screens fit in $look', (tester) async {
        final app = await AppHarness.start(
          tester,
          onRequest: server(user),
          signedInAs: user,
          language: language,
          dark: dark,
          textScale: scale,
          hasOnboarded: user != null,
        );
        await app.settle();
        if (user != null) {
          final sync = app.container.read(syncProvider);
          expect(sync.failure, isNull);
          expect(sync.lastSyncAt, isNotNull);
        }
        for (final MapEntry(key: name, value: path) in screens.entries) {
          await app.open(path);
          expect(app.location, path);
          await app.picture('$look/$name');
          final showsPond = await scrollThrough(tester, 'Canal side pond');
          expect(showsPond || withoutPond.contains(name), isTrue, reason: '$name shows its data');
          if (scale == 1) await app.picture('$look/$name-end');
          expect(tester.takeException(), isNull, reason: '$name in $look');
        }
        await app.close();
      });
    }
  }

  testWidgets('no estimate is shown once the pond is lower than it', (tester) async {
    // The farm fixture measures 2.9 mg/L; past days say 3.0.
    final app = await AppHarness.start(tester, signedInAs: farmer, onRequest: server(farmer));
    await app.settle();
    await app.open('/ponds');
    await tester.scrollUntilVisible(find.textContaining('already lower than is usual'), 300,
        scrollable: find.byType(Scrollable).last);
    expect(find.textContaining('mg/L, around'), findsNothing);
    await app.close();
  });
}
