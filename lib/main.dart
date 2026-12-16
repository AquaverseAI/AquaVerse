import 'core/config/mobile_policy.dart';
import 'core/config/environment_config.dart';
import 'shared/widgets/remote_test_gate.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'core/providers/data_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'core/storage/secure_token_storage.dart';
import 'core/providers/providers.dart';
import 'core/notifications/android_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/localization/app_translations.dart';
import 'core/providers/shared_preferences_provider.dart';
import 'core/router/app_router.dart';
import 'core/sync/connectivity_service.dart';
import 'core/sync/outbox_processor.dart';
import 'core/theme/app_theme.dart';
import 'l10n/app_localizations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Sanitized local diagnostics only; remote crash reporting requires provisioning.
  FlutterError.onError = (details) {
    if (kDebugMode) {
      FlutterError.presentError(details);
    } else {
      debugPrint('Flutter framework error: ${details.exception.runtimeType}');
    }
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught application error: ${error.runtimeType}');
    return true;
  };
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  final sharedPreferences = await SharedPreferences.getInstance();

  final storage = SecureTokenStorage(
    secureStorage: const FlutterSecureStorage(),
    preferences: sharedPreferences,
  );
  // Do not carry the former shared mock account into the guest build.
  if (EnvironmentConfig.isDemoGuest &&
      sharedPreferences.getBool('demo_guest_initialized') != true) {
    await storage.clearTokens();
    await sharedPreferences.setBool('demo_guest_initialized', true);
    await sharedPreferences.setBool('has_onboarded', false);
  }
  final initialScope = await storage.getActiveAccountId();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
        accountScopeProvider.overrideWith((ref) => initialScope),
      ],
      child: const RemoteTestGate(child: AquaVerseApp()),
    ),
  );
}

class AquaVerseApp extends ConsumerStatefulWidget {
  const AquaVerseApp({super.key});

  @override
  ConsumerState<AquaVerseApp> createState() => _AquaVerseAppState();
}

class _AquaVerseAppState extends ConsumerState<AquaVerseApp>
    with WidgetsBindingObserver {
  bool _notificationsInitialized = false;
  String? _promptedAccount;
  Timer? _retryTimer;
  bool _foreground = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await ref.read(androidNotificationsProvider).initialize(() {
          if (mounted) appRouter.push('/alerts');
        });
        if (!mounted) return;
        _notificationsInitialized = true;
        await _updateNotifications(ask: true);
      } catch (_) {}
    });
    _retryTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_foreground &&
          ref.read(accountScopeProvider) != null &&
          ref.read(connectivityProvider).valueOrNull == true) {
        unawaited(_refreshSession());
        ref.read(outboxProcessorProvider).syncOutbox();
        unawaited(_updateNotifications());
      }
    });
  }

  Future<void> _updateNotifications({bool ask = false}) async {
    if (!_notificationsInitialized || !mounted) return;
    final service = ref.read(androidNotificationsProvider);
    if (!service.ready) return;
    final account = ref.read(accountScopeProvider);
    final prompt = ask && account != null && _promptedAccount != account;
    if (prompt) _promptedAccount = account;
    try {
      await service.activate(
        account,
        account == null ? null : ref.read(dioProvider),
        prompt: prompt,
      );
    } catch (_) {}
  }

  Future<void> _refreshSession() async {
    final account = ref.read(accountScopeProvider);
    if (account == null) return;
    try {
      final token = await ref.read(sessionRefreshProvider).tokenFor(account);
      if (!mounted) return;
      if (token == null && !await ref.read(tokenStorageProvider).hasTokens()) {
        ref.read(accountScopeProvider.notifier).state = null;
        appRouter.go(
          EnvironmentConfig.isDemoGuest ? '/' : '/onboarding/mobile',
        );
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      unawaited(_refreshSession());
      ref.invalidate(mobilePolicyProvider);
      unawaited(_updateNotifications());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _retryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final policy = ref.watch(mobilePolicyProvider).valueOrNull;
    final updateRequired =
        policy != null &&
        policy.update != null &&
        policy.minimumBuild > EnvironmentConfig.buildNumber;
    ref.listen<String?>(accountScopeProvider, (previous, next) {
      if (previous != next) unawaited(_updateNotifications(ask: true));
    });

    // Listen to real-time connectivity
    ref.listen<AsyncValue<bool>>(connectivityProvider, (prev, next) {
      final isOnline = next.valueOrNull;
      if (isOnline == null) return;
      ref.read(isOfflineProvider.notifier).state = !isOnline;

      // When transitioning to online, trigger outbox processor
      final wasOnline = prev?.valueOrNull == true;
      if (!wasOnline && isOnline && ref.read(accountScopeProvider) != null) {
        ref.read(outboxProcessorProvider).syncOutbox();
        ref.invalidate(allPondsProvider);
        ref.invalidate(alertsListProvider);
        ref.invalidate(pondLogsProvider);
        ref.invalidate(pondRiskProvider);
        ref.invalidate(pondEventsProvider);
        ref.invalidate(advisoriesProvider);
      }
    });

    return MaterialApp.router(
      title: 'AquaVerse AI',
      debugShowCheckedModeBanner: false,
      routerConfig: appRouter,
      theme: AppTheme.light,
      locale: Locale(currentLang),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final offline = ref.watch(isOfflineProvider);
        if (!offline && (policy?.maintenance == true || updateRequired)) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.info_outline, size: 48),
                      Text(
                        policy?.maintenance == true
                            ? (currentLang == 'ta'
                                  ? 'பராமரிப்பு நடைபெறுகிறது'
                                  : 'Maintenance in progress')
                            : (currentLang == 'ta'
                                  ? 'புதிய பதிப்பு தேவை'
                                  : 'Update required'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      if (updateRequired)
                        FilledButton(
                          onPressed: () => launchUrl(
                            policy.update!,
                            mode: LaunchMode.externalApplication,
                          ),
                          child: Text(
                            currentLang == 'ta'
                                ? 'புதுப்பிக்கவும்'
                                : 'Update app',
                          ),
                        ),
                      TextButton(
                        onPressed: () => ref.invalidate(mobilePolicyProvider),
                        child: Text(
                          currentLang == 'ta'
                              ? 'மீண்டும் முயற்சி'
                              : 'Check again',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        return Column(
          children: [
            if (offline)
              Material(
                color: const Color(0xFF754B00),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 12,
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        currentLang == 'ta'
                            ? 'இணையம் இல்லை • சேமித்த தரவு மட்டுமே'
                            : 'Offline • saved data only when available',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(child: child ?? const SizedBox.shrink()),
          ],
        );
      },
    );
  }
}

// ── App-wide connectivity state ──────────────────────────────────────────────
final isOfflineProvider = StateProvider<bool>((ref) => false);
final syncStatusProvider = StateProvider<String?>((ref) => null);
// 'null' = idle | '2/3 syncing' | 'Synced' | 'Failed'
