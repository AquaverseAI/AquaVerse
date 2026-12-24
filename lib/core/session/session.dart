import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../network/api_failure.dart';
import '../providers/providers.dart';
import '../storage/onboarding_flag_store.dart';

enum SessionStage {
  /// Reading the stored session.
  restoring,

  /// The introduction has not been completed on this phone.
  firstLaunch,
  signedOut,

  /// Was signed in until the server ended the session.
  expired,

  /// Signed in to an account this app has no workspace for.
  restricted,

  /// Signed in, but the farmer has not said who and where they are.
  profileIncomplete,
  signedIn,
}

class SessionState {
  const SessionState(this.stage, {this.user, this.verified = false});

  final SessionStage stage;
  final UserProfile? user;

  /// Whether the server has confirmed the session since the app started. False
  /// when working offline from the stored profile.
  final bool verified;

  bool get isSignedIn =>
      stage == SessionStage.signedIn || stage == SessionStage.profileIncomplete;

  UserRole? get role => isSignedIn ? user?.appRole : null;
}

/// Owns who is signed in. The role always comes from the server's profile; the
/// one picked during the introduction only changes wording.
class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() => const SessionState(SessionStage.restoring);

  OnboardingFlagStore get _flags => ref.read(onboardingFlagsProvider);

  /// Opens from the stored session without waiting for the network, then
  /// checks it with the server.
  Future<void> restore() async {
    final stored = await ref.read(tokenStorageProvider).read();
    if (stored == null) {
      state = SessionState(
        _flags.hasOnboarded ? SessionStage.signedOut : SessionStage.firstLaunch,
      );
      return;
    }
    if (stored.profile != null) {
      _enter(stored.profile!, verified: false);
      unawaited(refreshProfile());
      return;
    }
    // Tokens without a profile: sign-in was cut off before /auth/me answered.
    if (!await refreshProfile() && state.stage == SessionStage.restoring) {
      state = const SessionState(SessionStage.signedOut);
    }
  }

  /// The introduction was completed; it is not shown again on this phone.
  Future<void> completeIntroduction() async {
    await _flags.setHasOnboarded(true);
    if (state.stage == SessionStage.firstLaunch) {
      state = const SessionState(SessionStage.signedOut);
    }
  }

  /// False when the server could not be asked; the session is then unchanged.
  Future<bool> refreshProfile() async {
    try {
      await _accept(await ref.read(apiClientProvider).getMe());
      return true;
    } on Object catch (e) {
      // A 401 has already ended the session through [handleExpired].
      final failure = ApiFailure.from(e);
      if (failure.kind == FailureKind.forbidden) await handleExpired();
      return false;
    }
  }

  Future<OtpRequested> requestCode(String phone) async {
    try {
      return await ref.read(apiClientProvider).requestOtp({'phone': phone});
    } on Object catch (e) {
      throw ApiFailure.from(e);
    }
  }

  Future<void> verifyCode({
    required String requestId,
    required String phone,
    required String code,
    required String language,
  }) async {
    final api = ref.read(apiClientProvider);
    try {
      final tokens = await api.verifyOtp({
        'request_id': requestId,
        'phone': phone,
        'otp': code,
        'preferred_language': language,
      });
      await ref.read(tokenStorageProvider).saveTokens(tokens);
      await _accept(await api.getMe());
    } on Object catch (e) {
      throw ApiFailure.from(e);
    }
  }

  Future<void> updateProfile(Map<String, dynamic> changes) async {
    try {
      await _accept(await ref.read(apiClientProvider).updateMe(changes));
    } on Object catch (e) {
      throw ApiFailure.from(e);
    }
  }

  /// Ends the session on the server when reachable, and always on this phone.
  /// Screens use [signOutProvider], which also removes the farm data.
  Future<void> signOut() async {
    final storage = ref.read(tokenStorageProvider);
    final stored = await storage.read();
    if (stored != null) {
      try {
        final pushToken = await ref.read(pushTokenProvider)();
        await ref
            .read(apiClientProvider)
            .logout({'refresh_token': stored.refreshToken, 'push_token': ?pushToken})
            .timeout(const Duration(seconds: 5));
      } on Object catch (e) {
        // Offline: the token is deleted below and expires on the server.
        ref.read(reportProvider)('sign-out was not confirmed by the server', e);
      }
    }
    await _leave(SessionStage.signedOut);
  }

  /// The server refused the refresh token.
  Future<void> handleExpired() => _leave(SessionStage.expired);

  Future<void> _leave(SessionStage stage) async {
    await ref.read(tokenStorageProvider).clear();
    state = SessionState(stage);
  }

  Future<void> _accept(UserProfile user) async {
    await ref.read(tokenStorageProvider).saveProfile(user);
    _enter(user, verified: true);
  }

  void _enter(UserProfile user, {required bool verified}) {
    state = SessionState(
      switch (user.appRole) {
        null => SessionStage.restricted,
        UserRole.farmer when !user.profileComplete => SessionStage.profileIncomplete,
        _ => SessionStage.signedIn,
      },
      user: user,
      verified: verified,
    );
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);

/// Signs out and removes the downloaded farm data. Entries that were not sent
/// yet stay on the phone for this person's next sign-in. An expired session
/// keeps everything, since the same person usually signs back in.
final signOutProvider = Provider<Future<void> Function()>((ref) => () async {
      await ref.read(databaseProvider).forgetSyncedData();
      await ref.read(sentPhotosProvider).clear();
      await ref.read(sessionProvider.notifier).signOut();
    });
