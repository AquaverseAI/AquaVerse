import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/alerts/alerts_screen.dart';
import '../../features/ask/ask_screen.dart';
import '../../features/farmer/crop_screen.dart';
import '../../features/farmer/photo_screen.dart';
import '../../features/farmer/today_screen.dart';
import '../../features/launch/introduction.dart';
import '../../features/launch/splash_screen.dart';
import '../../features/officer/officer_screens.dart';
import '../../features/pond/pond_screen.dart';
import '../../features/settings/settings_screens.dart';
import '../../features/shell/shell.dart';
import '../../features/sign_in/sign_in.dart';
import '../session/session.dart';
import 'route_guard.dart';

GoRoute _page(String path, Widget screen, {List<RouteBase> routes = const []}) =>
    GoRoute(path: path, builder: (_, _) => screen, routes: routes);

StatefulShellRoute _tabs(List<Destination> destinations, List<GoRoute> routes) =>
    StatefulShellRoute.indexedStack(
      builder: (_, _, tabs) => Shell(tabs: tabs, destinations: destinations),
      branches: [for (final route in routes) StatefulShellBranch(routes: [route])],
    );

GoRoute _pond(String path) => GoRoute(
      path: path,
      builder: (_, state) => PondScreen(pondId: state.pathParameters['id']!),
    );

final routerProvider = Provider<GoRouter>((ref) {
  // Going through the guard again whenever the session changes is what moves
  // people on after signing in, and out when a session ends.
  final changed = ValueNotifier(0);
  ref
    ..listen(sessionProvider, (_, _) => changed.value++)
    ..onDispose(changed.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: changed,
    redirect: (_, state) => redirectFor(ref.read(sessionProvider), state.matchedLocation),
    routes: [
      _page('/', const SplashScreen()),
      _page('/onboarding/welcome', const WelcomeScreen()),
      _page('/onboarding/language', const LanguageScreen()),
      _page('/onboarding/about', const AboutScreen()),
      _page('/onboarding/role', const RoleScreen()),
      _page('/login', const PhoneScreen(), routes: [_page('code', const CodeScreen())]),
      _page('/profile/setup', const ProfileSetupScreen()),
      _page('/restricted', const RestrictedScreen()),
      _tabs(farmerDestinations, [
        _page('/today', const TodayScreen()),
        _page('/ponds', const PondsScreen()),
        _page('/photo', const PhotoScreen()),
        _page('/ask', const AskScreen()),
        _page('/crop', const CropScreen()),
      ]),
      _tabs(officerDestinations, [
        _page('/officer/overview', const OverviewScreen()),
        _page('/officer/farms', const FarmsScreen()),
        _page('/officer/triage', const TriageScreen()),
        _page('/officer/visits', const VisitsScreen()),
        _page('/officer/assistant', const AskScreen()),
      ]),
      _pond('/ponds/:id'),
      _pond('/officer/farms/:id'),
      _page('/alerts', const AlertsScreen()),
      _page('/notifications', const NotificationsScreen()),
      _page('/unsent', const UnsentScreen()),
      _page('/settings', const SettingsScreen()),
      _page('/help', const HelpScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
