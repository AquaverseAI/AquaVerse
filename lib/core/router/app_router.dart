import 'package:go_router/go_router.dart';

import '../../shared/widgets/iris_transition.dart';
import '../../shared/widgets/smooth_page_transition.dart';
import '../../shared/widgets/tidal_design.dart';
import 'package:flutter/material.dart';

// Splash
import '../../features/splash/splash_screen.dart';

// Onboarding
import '../../features/onboarding/presentation/language_select_screen.dart';
import '../../features/onboarding/presentation/role_selection_screen.dart';
import '../../features/onboarding/presentation/phone_entry_screen.dart';
import '../../features/onboarding/presentation/otp_verify_screen.dart';

// Farmer Main
import '../../features/today/presentation/today_screen.dart';
import '../../features/log/presentation/log_entry_screen.dart';
import '../../features/log/presentation/demo_check_screen.dart';
import '../../features/ask/presentation/ask_screen.dart';
import '../../features/alerts/presentation/alerts_screen.dart';
import '../../features/crop/presentation/crop_screen.dart';

// Secondary
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/ponds/presentation/my_ponds_screen.dart';
import '../../features/ponds/presentation/pond_details_screen.dart';
import '../../features/help/presentation/help_center_screen.dart';

// Extension Officer
import '../../features/officer/presentation/officer_dashboard_screen.dart';
import '../../features/officer/presentation/officer_visit_log_screen.dart';
import '../../features/officer/presentation/officer_profile_screen.dart';

// Settings
import '../../features/settings/presentation/language_settings_screen.dart';

import 'route_guard.dart';
import '../config/environment_config.dart';
import '../../features/onboarding/presentation/demo_welcome_screen.dart';
import '../../features/today/presentation/demo_home_screen.dart';

Widget _farmerDesign(Widget child) => EnvironmentConfig.isDemoGuest
    ? Builder(
        builder: (context) =>
            Theme(data: Tidal.theme(Theme.of(context)), child: child),
      )
    : child;

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  redirect: (context, state) async {
    if (state.matchedLocation == '/') return null;
    if (EnvironmentConfig.isDemoGuest &&
        RouteGuard.publicRoutes.contains(state.matchedLocation)) {
      return '/';
    }
    final guard = await RouteGuard.getInstance();
    return guard.redirect(state.matchedLocation);
  },
  routes: [
    // ── Splash ──────────────────────────────────────────────────────────────
    GoRoute(
      path: '/',
      builder: (context, state) => EnvironmentConfig.isDemoGuest
          ? _farmerDesign(const TidalSplash(child: DemoWelcomeScreen()))
          : const SplashScreen(),
    ),

    // ── Onboarding ───────────────────────────────────────────────────────────
    GoRoute(
      path: '/login',
      pageBuilder: (context, state) => buildIrisTransitionPage(
        key: state.pageKey,
        child: const PhoneEntryScreen(),
      ),
    ),
    GoRoute(
      path: '/onboarding/language',
      pageBuilder: (context, state) => buildIrisTransitionPage(
        key: state.pageKey,
        child: const LanguageSelectScreen(),
      ),
    ),
    // ── NEW: Role Selection — Step 1 of 2-screen auth flow ────────────────────
    GoRoute(
      path: '/onboarding/role',
      pageBuilder: (context, state) => buildSmoothPushPage(
        key: state.pageKey,
        child: const RoleSelectionScreen(),
      ),
    ),
    GoRoute(
      path: '/onboarding/mobile',
      pageBuilder: (context, state) => buildSmoothPushPage(
        key: state.pageKey,
        child: const PhoneEntryScreen(),
      ),
    ),
    GoRoute(
      path: '/onboarding/otp',
      pageBuilder: (context, state) => buildSmoothPushPage(
        key: state.pageKey,
        child: const OtpVerifyScreen(),
      ),
    ),

    // ── Farmer Main Screens (Smooth Fade-Through Tab Transitions) ─────────────
    GoRoute(
      path: '/today',
      pageBuilder: (context, state) => buildSmoothFadeThroughPage(
        key: state.pageKey,
        child: EnvironmentConfig.isDemoGuest
            ? _farmerDesign(const DemoHomeScreen())
            : const TodayScreen(),
      ),
    ),
    GoRoute(
      path: '/log',
      pageBuilder: (context, state) => buildSmoothSlideUpPage(
        key: state.pageKey,
        child: _farmerDesign(
          EnvironmentConfig.isDemoGuest
              ? const DemoCheckScreen()
              : const LogEntryScreen(),
        ),
      ),
    ),
    GoRoute(
      path: '/ask',
      pageBuilder: (context, state) => buildSmoothFadeThroughPage(
        key: state.pageKey,
        child: _farmerDesign(const AskScreen()),
      ),
    ),
    GoRoute(
      path: '/alerts',
      pageBuilder: (context, state) => buildSmoothFadeThroughPage(
        key: state.pageKey,
        child: _farmerDesign(const AlertsScreen()),
      ),
    ),
    GoRoute(
      path: '/crop',
      pageBuilder: (context, state) => buildSmoothFadeThroughPage(
        key: state.pageKey,
        child: _farmerDesign(const CropScreen()),
      ),
    ),

    // ── Secondary Screens (Smooth Push & Slide Transitions) ───────────────────
    GoRoute(
      path: '/profile',
      pageBuilder: (context, state) => buildSmoothPushPage(
        key: state.pageKey,
        child: _farmerDesign(const ProfileScreen()),
      ),
    ),
    GoRoute(
      path: '/ponds',
      pageBuilder: (context, state) => buildSmoothPushPage(
        key: state.pageKey,
        child: _farmerDesign(const MyPondsScreen()),
      ),
    ),
    GoRoute(
      path: '/pond-details',
      pageBuilder: (context, state) => buildSmoothPushPage(
        key: state.pageKey,
        child: _farmerDesign(const PondDetailsScreen()),
      ),
    ),
    GoRoute(
      path: '/help',
      pageBuilder: (context, state) => buildSmoothSlideUpPage(
        key: state.pageKey,
        child: _farmerDesign(const HelpCenterScreen()),
      ),
    ),

    // ── Extension Officer Suite (Smooth Push & Slide Transitions) ────────────
    GoRoute(
      path: '/officer/dashboard',
      pageBuilder: (context, state) => buildSmoothFadeThroughPage(
        key: state.pageKey,
        child: const OfficerDashboardScreen(),
      ),
    ),
    GoRoute(
      path: '/officer/visit-log',
      pageBuilder: (context, state) => buildSmoothSlideUpPage(
        key: state.pageKey,
        child: const OfficerVisitLogScreen(),
      ),
    ),
    GoRoute(
      path: '/officer/profile',
      pageBuilder: (context, state) => buildSmoothPushPage(
        key: state.pageKey,
        child: const OfficerProfileScreen(),
      ),
    ),

    // ── Settings ─────────────────────────────────────────────────────────────
    GoRoute(
      path: '/settings/language',
      pageBuilder: (context, state) => buildSmoothPushPage(
        key: state.pageKey,
        child: _farmerDesign(const LanguageSettingsScreen()),
      ),
    ),
  ],
);
