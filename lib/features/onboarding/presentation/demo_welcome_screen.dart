import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/environment_config.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/providers.dart';
import '../../../core/storage/onboarding_flag_store.dart';
import '../../../core/storage/secure_token_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/tidal_design.dart';

class DemoWelcomeScreen extends ConsumerStatefulWidget {
  const DemoWelcomeScreen({super.key});
  @override
  ConsumerState<DemoWelcomeScreen> createState() => _DemoWelcomeScreenState();
}

class _DemoWelcomeScreenState extends ConsumerState<DemoWelcomeScreen> {
  bool busy = true, returning = false, canCreate = false;
  String? error;
  String lang = 'en';
  static const languages = {
    'en': 'English',
    'ta': 'தமிழ்',
    'hi': 'हिन्दी',
    'te': 'తెలుగు',
  };
  String t(String en, String ta, String hi, String te) => switch (lang) {
    'ta' => ta,
    'hi' => hi,
    'te' => te,
    _ => en,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => restore());
  }

  Future<void> restore() async {
    if (!mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final flags = await OnboardingFlagStore.create();
      if (!mounted) return;
      returning = flags.hasOnboarded;
      lang = returning ? flags.selectedLanguage : 'en';
      final storage = ref.read(tokenStorageProvider);
      final existing = SecureTokenStorage.accountIdFromToken(
        await storage.getAccessToken(),
      );
      if (!mounted) return;
      if (existing == null) {
        setState(() {
          canCreate = true;
          busy = false;
        });
        return;
      }
      try {
        final token = await ref.read(sessionRefreshProvider).tokenFor(existing);
        if (!mounted) return;
        if (token == null) {
          setState(() {
            busy = false;
            canCreate = true;
            error = t(
              'Your previous session has ended. Start a new practice session.',
              'முந்தைய அமர்வு முடிந்தது. புதிய பயிற்சியைத் தொடங்கவும்.',
              'पिछला सत्र समाप्त हो गया। नया अभ्यास शुरू करें।',
              'గత సెషన్ ముగిసింది. కొత్త అభ్యాసాన్ని ప్రారంభించండి.',
            );
          });
          return;
        }
        final me = await ref.read(authSessionApiProvider).getMe();
        if (!mounted) return;
        if (me.id.toLowerCase() != existing || me.role != 'farmer') {
          throw StateError('Invalid guest identity');
        }
        await enter(existing, flags);
      } on DioException catch (e) {
        if (!mounted) return;
        if (e.response == null && !await storage.isAccessTokenExpired()) {
          if (mounted) await enter(existing, flags);
        } else {
          if (!mounted) return;
          setState(() {
            busy = false;
            canCreate = false;
            error = t(
              'Could not restore your session. Check your internet connection and retry.',
              'இணைப்பைச் சரிபார்த்து மீண்டும் முயற்சிக்கவும்.',
              'इंटरनेट कनेक्शन जाँचकर फिर कोशिश करें।',
              'ఇంటర్నెట్ కనెక్షన్ తనిఖీ చేసి మళ్లీ ప్రయత్నించండి.',
            );
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          canCreate = false;
          error = 'Unable to restore practice session. Retry.';
        });
      }
    }
  }

  Future<void> enter(String account, OnboardingFlagStore flags) async {
    await flags.setSelectedLanguage(lang);
    await flags.setSelectedRole('farmer');
    await flags.setHasOnboarded(true);
    if (!mounted) return;
    await ref.read(appLanguageProvider.notifier).setLanguage(lang);
    if (!mounted) return;
    ref.read(accountScopeProvider.notifier).state = account;
    context.go('/today');
  }

  Future<void> start() async {
    if (busy || !canCreate) return;
    setState(() {
      busy = true;
      error = null;
    });
    final dio = Dio(
      BaseOptions(
        baseUrl: EnvironmentConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 75),
        followRedirects: false,
      ),
    );
    try {
      final response = await dio.post<Map<String, dynamic>>('/v1/demo/session');
      final session = AuthTokenResponse.fromJson(response.data!);
      final account = SecureTokenStorage.accountIdFromToken(
        session.accessToken,
      );
      if (account == null ||
          session.role != 'farmer' ||
          session.refreshToken?.isNotEmpty != true) {
        throw StateError('Invalid guest session');
      }
      if (!mounted) return;
      await ref
          .read(tokenStorageProvider)
          .saveTokens(
            accessToken: session.accessToken,
            refreshToken: session.refreshToken!,
            expiresInSeconds: session.expiresIn,
            role: 'farmer',
          );
      final flags = await OnboardingFlagStore.create();
      if (mounted) await enter(account, flags);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = t(
            'Could not start. The test server may be waking up. Please retry.',
            'தொடங்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.',
            'शुरू नहीं हो सका। फिर कोशिश करें।',
            'ప్రారంభించలేకపోయాము. మళ్లీ ప్రయత్నించండి.',
          );
        });
      }
    } finally {
      dio.close(force: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              children: [
                TidalEntrance(
                  child: TidalPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            TidalMark(size: 46),
                            SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                'AquaVerse AI',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 23,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 40),
                        Text(
                          returning
                              ? t(
                                  'Welcome back',
                                  'மீண்டும் வரவேற்கிறோம்',
                                  'फिर स्वागत है',
                                  'మళ్లీ స్వాగతం',
                                )
                              : t(
                                  'Welcome to your farm',
                                  'உங்கள் பண்ணைக்கு வரவேற்கிறோம்',
                                  'अपने फार्म में स्वागत है',
                                  'మీ చెరువుకు స్వాగతం',
                                ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            height: 1.22,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          t(
                            'Explore your pond. Record checks. Track your progress.',
                            'உங்கள் குளத்தைப் பாருங்கள், பதிவுகளைச் செய்யுங்கள்.',
                            'तालाब देखें, जाँच दर्ज करें।',
                            'చెరువును చూడండి, తనిఖీలు నమోదు చేయండి.',
                          ),
                          style: const TextStyle(
                            color: Color(0xFFD2F2EC),
                            fontSize: 16,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'SMART AQUACULTURE',
                          style: TextStyle(
                            color: Tidal.mint,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                if (!busy && !returning) ...[
                  Text(
                    t(
                      'Choose your language',
                      'மொழியைத் தேர்ந்தெடுக்கவும்',
                      'भाषा चुनें',
                      'భాషను ఎంచుకోండి',
                    ),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in languages.entries)
                    TidalEntrance(
                      order: 1,
                      child: Card(
                        color: lang == entry.key
                            ? AppColors.primary100
                            : Colors.white,
                        child: ListTile(
                          key: ValueKey('demo-language-${entry.key}'),
                          title: Text(entry.value),
                          leading: const Icon(Icons.translate),
                          trailing: Icon(
                            lang == entry.key
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            color: AppColors.primary700,
                          ),
                          onTap: () => setState(() => lang = entry.key),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                ],
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(error!, style: TextStyle(color: colors.error)),
                  ),
                if (busy) ...[
                  const Center(child: CircularProgressIndicator()),
                  const SizedBox(height: 16),
                  Text(
                    t(
                      'Connecting to AquaVerse…',
                      'இணைக்கிறது…',
                      'जुड़ रहा है…',
                      'కనెక్ట్ అవుతోంది…',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ] else
                  FilledButton(
                    onPressed: canCreate ? start : restore,
                    child: Text(
                      canCreate
                          ? t(
                              'Get started',
                              'தொடங்குங்கள்',
                              'शुरू करें',
                              'ప్రారంభించండి',
                            )
                          : t(
                              'Retry',
                              'மீண்டும் முயற்சி',
                              'फिर कोशिश करें',
                              'మళ్లీ ప్రయత్నించండి',
                            ),
                    ),
                  ),
                const SizedBox(height: 20),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Guest access · Practice data only. No phone number or OTP needed. AI and media are unavailable in this build.',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
