import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aquaverse_farmer_app/core/providers/shared_preferences_provider.dart';
import 'package:aquaverse_farmer_app/core/services/bhashini_tts_service.dart';
import 'package:aquaverse_farmer_app/shared/widgets/speaker_button.dart';
import 'package:aquaverse_farmer_app/shared/widgets/status_disc.dart';
import 'package:aquaverse_farmer_app/shared/widgets/staleness_badge.dart';
import 'package:aquaverse_farmer_app/shared/widgets/blind_state_banner.dart';
import 'package:aquaverse_farmer_app/features/onboarding/presentation/role_selection_screen.dart';
import 'package:aquaverse_farmer_app/features/onboarding/presentation/language_select_screen.dart';
import 'package:aquaverse_farmer_app/features/onboarding/presentation/phone_entry_screen.dart';
import 'package:aquaverse_farmer_app/features/onboarding/presentation/otp_verify_screen.dart';
import 'package:aquaverse_farmer_app/features/onboarding/presentation/controllers/onboarding_controller.dart';

class FakeBhashiniTtsService implements BhashiniTtsService {
  FakeBhashiniTtsService({this.result = true});
  final bool result;
  String? spokenText;
  String? spokenLanguage;
  @override
  Future<bool> speakText({
    required String text,
    required String langCode,
  }) async {
    spokenText = text;
    spokenLanguage = langCode;
    return result;
  }

  @override
  Future<void> stop() async {}
}

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  group('Shared Widgets Verification', () {
    testWidgets('SpeakerButton invokes speech with text and locale', (
      WidgetTester tester,
    ) async {
      final speech = FakeBhashiniTtsService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            bhashiniTtsServiceProvider.overrideWithValue(speech),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SpeakerButton(textToSpeak: 'Test Audio Prompt'),
            ),
          ),
        ),
      );

      expect(find.byType(SpeakerButton), findsOneWidget);
      expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);

      await tester.tap(find.byType(SpeakerButton));
      await tester.pump();

      expect(speech.spokenText, 'Test Audio Prompt');
      expect(speech.spokenLanguage, 'en');
      expect(find.byType(SnackBar), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('SpeakerButton reports unavailable speech', (tester) async {
      final speech = FakeBhashiniTtsService(result: false);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [bhashiniTtsServiceProvider.overrideWithValue(speech)],
          child: const MaterialApp(
            home: Scaffold(
              body: SpeakerButton(textToSpeak: 'Test Audio Prompt'),
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.volume_up_rounded));
      await tester.pumpAndSettle();
      expect(
        find.text('Speech unavailable. Check installed language voices.'),
        findsOneWidget,
      );
    });

    testWidgets('StatusDisc renders qualitative level', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: StatusDisc(status: PondStatusLevel.good)),
        ),
      );

      expect(find.text('Good'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    });

    testWidgets('StalenessBadge renders timestamp label', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: StalenessBadge(customText: 'Data as of 4h ago')),
        ),
      );

      expect(find.text('Data as of 4h ago'), findsOneWidget);
    });

    testWidgets('BlindStateBanner renders suppression alert', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlindStateBanner(
              suppressionReason:
                  'Data unavailable — no log in 3 days. Alerts paused.',
            ),
          ),
        ),
      );

      expect(find.text('Alert Suppression Active'), findsOneWidget);
      expect(find.textContaining('no log in 3 days'), findsOneWidget);
    });
  });

  group('Onboarding Screens Flow Verification', () {
    testWidgets(
      'LanguageSelectScreen renders four languages and Continue button',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: const MaterialApp(home: LanguageSelectScreen()),
          ),
        );

        expect(find.text('Select Language'), findsOneWidget);
        expect(find.text('English'), findsWidgets);
        expect(find.text('தமிழ்'), findsOneWidget);
        expect(find.text('हिन्दी'), findsOneWidget);
        expect(find.text('తెలుగు'), findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('language-hi')));
        await tester.pumpAndSettle();
        expect(find.text('भाषा चुनें'), findsOneWidget);
        expect(find.text('जारी रखें'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('language-te')));
        await tester.pumpAndSettle();
        expect(find.text('భాష ఎంచుకోండి'), findsOneWidget);
      },
    );

    testWidgets(
      'RoleSelectionScreen renders Farmer and Extension Officer cards',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: const MaterialApp(home: RoleSelectionScreen()),
          ),
        );

        expect(find.text('Who are you?'), findsOneWidget);
        expect(find.text('Farmer'), findsOneWidget);
        expect(find.text('Extension Officer'), findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);
        expect(find.text('Please select a role to continue'), findsOneWidget);

        // Tap Farmer card -> validation text disappears
        await tester.tap(find.text('Farmer'));
        await tester.pump();
        expect(find.text('Please select a role to continue'), findsNothing);
      },
    );

    testWidgets(
      'PhoneEntryScreen renders fixed +91 prefix and Send OTP button with role summary',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: const MaterialApp(home: PhoneEntryScreen()),
          ),
        );

        expect(find.text('+91'), findsOneWidget);
        expect(find.text('Enter your phone number'), findsOneWidget);
        expect(find.text('Send OTP'), findsOneWidget);
        // Renders selected role summary chip with change option
        expect(find.text('Farmer'), findsOneWidget);
        expect(find.text('Change'), findsOneWidget);
        // Crucial: full multi-card role selector must NOT be present
        expect(find.text('SELECT ACCOUNT ROLE'), findsNothing);
        expect(find.text('1 Pond Access'), findsNothing);
        expect(find.text('Multi-Pond Access'), findsNothing);
      },
    );

    testWidgets(
      'OtpVerifyScreen renders without overflow on narrow mobile screens (320dp)',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320 * 2.0, 568 * 2.0);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: const MaterialApp(home: OtpVerifyScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Verify OTP'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('OtpVerifyScreen renders in Tamil without overflow', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360 * 2.0, 640 * 2.0);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
      container
          .read(onboardingControllerProvider.notifier)
          .selectLanguage('ta');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: OtpVerifyScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('OTP சரிபார்க்கவும்'), findsOneWidget);

      final exc = tester.takeException();
      expect(exc, isNull);
    });

    testWidgets(
      'RoleSelectionScreen renders in Tamil on 320dp screen without overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320 * 2.0, 568 * 2.0);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);
        container
            .read(onboardingControllerProvider.notifier)
            .selectLanguage('ta');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: RoleSelectionScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('நீங்கள் யார்?'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PhoneEntryScreen renders in Tamil on 320dp screen without overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320 * 2.0, 568 * 2.0);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);
        container
            .read(onboardingControllerProvider.notifier)
            .selectLanguage('ta');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: PhoneEntryScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('+91'), findsOneWidget);
        expect(find.text('OTP அனுப்பவும்'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    for (final entry in {
      'hi': ['आप कौन हैं?', 'अपना मोबाइल नंबर दर्ज करें', 'OTP सत्यापित करें'],
      'te': ['మీరు ఎవరు?', 'మీ మొబైల్ నంబర్ నమోదు చేయండి', 'OTP ధృవీకరించండి'],
    }.entries) {
      testWidgets('${entry.key} onboarding screens at 320dp', (tester) async {
        tester.view.physicalSize = const Size(640, 1136);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);
        container
            .read(onboardingControllerProvider.notifier)
            .selectLanguage(entry.key);
        final screens = [
          const RoleSelectionScreen(),
          const PhoneEntryScreen(),
          const OtpVerifyScreen(),
        ];
        for (var i = 0; i < screens.length; i++) {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(home: screens[i]),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text(entry.value[i]), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });
    }
  });
}
