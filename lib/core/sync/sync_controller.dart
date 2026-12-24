import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/legacy_import.dart';
import '../models/models.dart';
import '../network/api_failure.dart';
import '../preferences/app_preferences.dart';
import '../providers/providers.dart';
import '../session/session.dart';
import 'connectivity_service.dart';
import 'sync_engine.dart';

class SyncStatus {
  const SyncStatus({this.running = false, this.lastSyncAt, this.failure});

  final bool running;

  /// When the server last answered in full.
  final DateTime? lastSyncAt;
  final ApiFailure? failure;

  bool get isOffline => failure?.kind == FailureKind.offline;
}

final syncEngineProvider = Provider<SyncEngine>((ref) => SyncEngine(
      db: ref.watch(databaseProvider),
      api: ref.watch(apiClientProvider),
      dio: ref.watch(dioProvider),
      uploadDio: createUploadDio(),
      sentPhotos: ref.watch(sentPhotosProvider),
    ));

/// Decides when to sync while the app is open: on start, when a connection
/// comes back, after each saved entry, and every [_interval].
class SyncController extends Notifier<SyncStatus> {
  static const _interval = Duration(minutes: 2);

  Timer? _timer;
  bool _checkedLegacy = false;

  @override
  SyncStatus build() {
    final signedIn = ref.watch(sessionProvider.select((s) => s.isSignedIn ? s.user!.sub : null));
    ref.onDispose(() => _timer?.cancel());
    _checkedLegacy = false;
    if (signedIn == null) return const SyncStatus();
    ref.listen(connectivityProvider, (previous, next) {
      if (next.valueOrNull == true && previous?.valueOrNull == false) syncNow();
    });
    // The server must know before the person closes the app.
    ref.listen(languageProvider, (_, _) => syncNow());
    Future.microtask(_start);
    return const SyncStatus();
  }

  Future<void> _start() async {
    final db = ref.read(databaseProvider);
    final saved = await db.getSetting(SyncEngine.lastSyncKey);
    if (saved != null) state = SyncStatus(lastSyncAt: DateTime.parse(saved));
    _timer = Timer.periodic(_interval, (_) => syncNow());
    await syncNow();
  }

  /// Runs once per sign-in, after a sync: it needs to know the account's ponds.
  Future<void> _importLegacy() async {
    if (_checkedLegacy) return;
    _checkedLegacy = true;
    try {
      final db = ref.read(databaseProvider);
      final file = await ref.read(legacyDatabaseProvider)();
      final left = await importLegacyEntries(db, ref.read(sessionProvider).user!.sub, file);
      ref.read(legacyEntriesLeftProvider.notifier).state = left;
      if ((await db.outboxItems()).isNotEmpty) unawaited(syncNow());
    } on Object catch (e) {
      // The old file is still there; tried again at the next start.
      ref.read(reportProvider)('entries of the earlier version were not imported', e);
    }
  }

  Future<void> syncNow() async {
    final SyncEngine engine;
    try {
      engine = ref.read(syncEngineProvider);
    } on Object {
      return; // Signed out in the meantime.
    }
    state = SyncStatus(running: true, lastSyncAt: state.lastSyncAt, failure: state.failure);
    final SyncOutcome outcome;
    try {
      outcome = await engine.run();
    } on Object catch (e) {
      // Signing out closes the database under a running sync.
      if (!ref.read(sessionProvider).isSignedIn) return;
      ref.read(reportProvider)('sync failed', e);
      state = SyncStatus(lastSyncAt: state.lastSyncAt, failure: ApiFailure.from(e));
      return;
    }
    if (!ref.read(sessionProvider).isSignedIn) return;
    state = SyncStatus(
      lastSyncAt: outcome.failure == null ? DateTime.now() : state.lastSyncAt,
      failure: outcome.failure,
    );
    if (outcome.newNotifications.isNotEmpty) {
      ref.read(newNotificationsProvider.notifier).state = outcome.newNotifications;
    }
    if (outcome.failure == null) {
      await _importLegacy();
      await _sendLanguage();
    }
  }

  /// The server writes notifications in the account's language.
  Future<void> _sendLanguage() async {
    final language = ref.read(languageProvider);
    if (ref.read(sessionProvider).user?.preferredLanguage == language) return;
    try {
      await ref.read(sessionProvider.notifier).updateProfile({'preferred_language': language});
    } on Object catch (e) {
      ref.read(reportProvider)('language was not saved on the server', e);
    }
  }
}

/// The latest unread notifications to arrive while the app is open.
final newNotificationsProvider = StateProvider<List<AppNotification>>((_) => const []);

final syncProvider = NotifierProvider<SyncController, SyncStatus>(SyncController.new);
