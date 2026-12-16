import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/storage/onboarding_flag_store.dart';
import '../../core/network/auth_api_service.dart';

final splashControllerProvider = Provider<SplashController>((ref) {
  final authApiService = ref.watch(authApiServiceProvider);
  return SplashController(authApiService);
});

/// Controller managing splash resolution adhering to AGENTS.md routing table:
///
/// |  | Valid/refreshable token? | Route destination |
/// |---|---|---|
/// | false | — | Full Onboarding (`/onboarding/language`) |
/// | true | Yes | Today Dashboard (`/today` or `/officer/dashboard`) |
/// | true | No | Re-login (`/onboarding/mobile` — OTP only, no language/role pickers) |
///
/// NOTE: The "Re-login" branch skips language and role screens entirely.
/// Returning users already set their language+role during first onboarding.
/// Only new users (has_onboarded=false) see language+role screens.
class SplashController {
  final AuthApiService _authApiService;

  SplashController(this._authApiService);

  Future<String> determineNextRoute() async {
    try {
      final flagStore = await OnboardingFlagStore.create();
      final hasOnboarded = flagStore.hasOnboarded;

      // BRANCH 1: Not Onboarded -> Full Onboarding (language + role + phone + OTP)
      if (!hasOnboarded) {
        return '/onboarding/language';
      }

      // BRANCH 2 & 3: Onboarded -> Check token validity
      try {
        final authResponse = await _authApiService.refreshToken().timeout(
          const Duration(seconds: 6),
          onTimeout: () => throw TimeoutException('Token refresh timed out'),
        );

        if (authResponse.success && authResponse.token != null) {
          // BRANCH 2: Valid Token -> Home (Backend verified role is authoritative)
          final verifiedRole = authResponse.role;
          if (verifiedRole == 'officer') {
            return '/officer/dashboard';
          } else if (verifiedRole == 'farmer') {
            return '/today';
          } else {
            // Unverified or missing role -> safe re-login with role selection
            return '/onboarding/role';
          }
        } else {
          // BRANCH 3: Invalid/Expired Token -> Re-login (OTP only, no language/role pickers)
          // AGENTS.md: returning users skip language & role — go straight to phone entry.
          return '/onboarding/mobile';
        }
      } catch (e) {
        // Token check failed/network error -> Re-login OTP entry (same as Branch 3)
        return '/onboarding/mobile';
      }
    } catch (e) {
      // Storage read error -> Default to Full Onboarding
      return '/onboarding/language';
    }
  }
}
