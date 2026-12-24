import '../models/models.dart';
import '../session/session.dart';

/// The landing page for a session.
String homeFor(SessionState session) => switch (session.stage) {
      SessionStage.restoring => '/',
      SessionStage.firstLaunch => '/onboarding/welcome',
      SessionStage.signedOut || SessionStage.expired => '/login',
      SessionStage.restricted => '/restricted',
      SessionStage.profileIncomplete => '/profile/setup',
      SessionStage.signedIn =>
        session.role == UserRole.officer ? '/officer/overview' : '/today',
    };

/// Where to go instead of [location], or null when it is allowed.
///
/// Decides only what the app shows. The server checks every request against the
/// signed-in account regardless of what a client displays.
String? redirectFor(SessionState session, String location) {
  bool under(String root) => location == root || location.startsWith('$root/');

  final allowed = switch (session.stage) {
    // The splash screen moves on by itself once the session is known.
    SessionStage.restoring => location == '/',
    SessionStage.firstLaunch => location == '/' || under('/onboarding') || under('/login'),
    SessionStage.signedOut || SessionStage.expired => location == '/' || under('/login'),
    SessionStage.restricted => location == '/' || location == '/restricted',
    SessionStage.profileIncomplete => location == '/' || location == '/profile/setup',
    SessionStage.signedIn => location == '/' ||
        _shared.any(under) ||
        switch (session.role) {
          UserRole.farmer => _farmer.any(under),
          UserRole.officer => under('/officer'),
          null => false,
        },
  };
  return allowed ? null : homeFor(session);
}

const _shared = ['/alerts', '/notifications', '/settings', '/unsent', '/help'];
const _farmer = ['/today', '/ponds', '/photo', '/ask', '/crop'];
