import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/core/router/route_guard.dart';
import 'package:aquaverse_farmer_app/core/session/session.dart';
import 'package:flutter_test/flutter_test.dart';

SessionState signedIn(String role) =>
    SessionState(SessionStage.signedIn, user: UserProfile(sub: 'u', role: role));

void main() {
  test('each stage has one landing page', () {
    String home(SessionStage stage) => homeFor(SessionState(stage));
    expect(home(SessionStage.firstLaunch), '/onboarding/welcome');
    expect(home(SessionStage.signedOut), '/login');
    expect(home(SessionStage.expired), '/login');
    expect(home(SessionStage.profileIncomplete), '/profile/setup');
    expect(homeFor(signedIn('farmer')), '/today');
    expect(homeFor(signedIn('staff')), '/officer/overview');
  });

  test('signing out does not repeat the introduction', () {
    const state = SessionState(SessionStage.signedOut);
    expect(redirectFor(state, '/onboarding/language'), '/login');
    expect(redirectFor(state, '/login/code'), isNull);
  });

  test('farm screens need a session', () {
    for (final path in ['/today', '/ponds/1', '/officer/overview', '/settings']) {
      expect(redirectFor(const SessionState(SessionStage.signedOut), path), '/login');
      expect(redirectFor(const SessionState(SessionStage.restoring), path), '/');
    }
  });

  test('farmers and officers each stay in their own workspace', () {
    expect(redirectFor(signedIn('farmer'), '/officer/triage'), '/today');
    expect(redirectFor(signedIn('staff'), '/photo'), '/officer/overview');
    expect(redirectFor(signedIn('farmer'), '/ponds/abc'), isNull);
    expect(redirectFor(signedIn('staff'), '/officer/visits'), isNull);
    expect(redirectFor(signedIn('farmer'), '/alerts'), isNull);
    expect(redirectFor(signedIn('farmer'), '/login'), '/today');
  });

  test('a role the app does not know opens nothing', () {
    expect(UserRole.fromApi('admin'), isNull);
    expect(redirectFor(const SessionState(SessionStage.restricted), '/today'), '/restricted');
  });

  test('an unfinished profile is completed first', () {
    const state = SessionState(
      SessionStage.profileIncomplete,
      user: UserProfile(sub: 'u', role: 'farmer'),
    );
    expect(redirectFor(state, '/today'), '/profile/setup');
  });
}
