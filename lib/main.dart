import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/models/models.dart';
import 'core/notifications/local_notifications.dart';
import 'core/notifications/push.dart';
import 'core/preferences/app_preferences.dart';
import 'core/providers/providers.dart';
import 'core/providers/shared_preferences_provider.dart';
import 'core/router/app_router.dart';
import 'core/session/session.dart';
import 'core/sync/background_sync.dart';
import 'core/sync/sync_controller.dart';
import 'core/theme/app_theme.dart';
import 'core/widget/pond_widget.dart';
import 'features/launch/splash_screen.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final preferences = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      pushTokenProvider.overrideWith((ref) => ref.watch(pushProvider).token),
    ],
    child: const AquaVerseApp(),
  ));
}

class AquaVerseApp extends ConsumerStatefulWidget {
  const AquaVerseApp({super.key});

  @override
  ConsumerState<AquaVerseApp> createState() => _AquaVerseAppState();
}

class _AquaVerseAppState extends ConsumerState<AquaVerseApp> {
  late final AppLifecycleListener _lifecycle;

  /// The pond of a tapped notification, until the app is ready to open it.
  String? _toOpen;

  static bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      if (ref.read(sessionProvider).isSignedIn) ref.read(syncProvider.notifier).syncNow();
    });
    unawaited(ref.read(sessionProvider.notifier).restore());
    if (_isMobile) unawaited(_startNotifications());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _startNotifications() async {
    try {
      await ref.read(localNotificationsProvider).start(onOpen: _open);
      await ref.read(pushProvider).start(onOpen: _open, onBackground: onBackgroundPush);
      if (ref.read(sessionProvider).isSignedIn) await _signedIn();
    } on Object catch (e) {
      ref.read(reportProvider)('notifications could not start', e);
    }
  }

  Future<void> _signedIn() async {
    await ref.read(localNotificationsProvider).askPermission();
    await scheduleBackgroundSync();
    await ref.read(pushProvider).register();
  }

  Future<void> _widgetWork = Future.value();

  /// One at a time, each looking at the session when it starts: a late update
  /// must not put the farm back after signing out.
  Future<void> _updateWidget() => _widgetWork = _widgetWork.then((_) async {
        if (!_isMobile || !mounted) return;
        final language = ref.read(languageProvider);
        try {
          final widget = ref.read(pondWidgetProvider);
          if (ref.read(sessionProvider).isSignedIn) {
            await widget.show(ref.read(databaseProvider), language);
          } else {
            await widget.clear(language);
          }
        } on Object catch (e) {
          // Signing out closes the database under it; the widget is cleared next.
          if (mounted) ref.read(reportProvider)('the home-screen widget was not updated', e);
        }
      });

  void _open(String pondId) {
    _toOpen = pondId;
    _openPending();
  }

  void _openPending() {
    final pondId = _toOpen;
    final session = ref.read(sessionProvider);
    if (pondId == null ||
        session.stage != SessionStage.signedIn ||
        !ref.read(launchFinishedProvider)) {
      return;
    }
    _toOpen = null;
    final path = pondId.isEmpty
        ? '/notifications'
        : session.role == UserRole.officer
            ? '/officer/farms/$pondId'
            : '/ponds/$pondId';
    // After the page the app is currently moving to.
    WidgetsBinding.instance
        .addPostFrameCallback((_) => unawaited(ref.read(routerProvider).push(path)));
  }

  @override
  Widget build(BuildContext context) {
    ref
      // Starts syncing on sign-in and keeps it running on every screen.
      // Every sync ends with the current farm on the home-screen widget, also one
      // that failed: the language may have changed.
      ..listen(syncProvider, (before, now) {
        if ((before?.running ?? false) && !now.running) unawaited(_updateWidget());
      })
      ..listen(launchFinishedProvider, (_, _) => _openPending())
      ..listen(sessionProvider.select((s) => s.stage), (before, stage) {
        if (!_isMobile || before == stage) return;
        if (stage == SessionStage.signedOut || stage == SessionStage.expired) {
          unawaited(_updateWidget());
        }
        if (stage == SessionStage.signedIn) {
          _signedIn().ignore();
          _openPending();
        } else if (stage == SessionStage.signedOut && before != SessionStage.restoring) {
          cancelBackgroundSync().ignore();
          ref.read(pushProvider).register().ignore();
        }
      })
      ..listen(newNotificationsProvider, (_, notes) {
        if (!_isMobile) return;
        // Android does not show a push while the app is open.
        for (final note in notificationsToShow(notes, pushWorks: false)) {
          ref.read(localNotificationsProvider).show(note).ignore();
        }
      });
    return MaterialApp.router(
      title: 'AquaVerse',
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      // Pages with an app bar or a picture at the top choose their own.
      builder: (context, child) => AnnotatedRegion(
        value: AppTheme.systemBars(Theme.of(context).brightness),
        child: child!,
      ),
      locale: Locale(ref.watch(languageProvider)),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
