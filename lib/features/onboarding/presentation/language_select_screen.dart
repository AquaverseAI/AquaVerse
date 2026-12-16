import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/onboarding_scaffold.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/speaker_button.dart';
import 'controllers/onboarding_controller.dart';

class LanguageSelectScreen extends ConsumerWidget {
  const LanguageSelectScreen({super.key});

  static const languages = {
    'en': ('English', 'English'),
    'ta': ('தமிழ்', 'Tamil'),
    'hi': ('हिन्दी', 'Hindi'),
    'te': ('తెలుగు', 'Telugu'),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(onboardingControllerProvider).selectedLanguage;
    final l10n = lookupAppLocalizations(Locale(selected));
    return OnboardingScaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppTheme.pageMargin),
          children: [
            const SizedBox(height: 16),
            const Icon(
              Icons.translate_rounded,
              size: 56,
              color: AppColors.langAccentPrimary,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        l10n.selectLanguage,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.langTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.selectLanguageSubtitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.langTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                SpeakerButton(
                  textToSpeak:
                      '${l10n.selectLanguage}. ${l10n.selectLanguageSubtitle}',
                  languageCode: selected,
                ),
              ],
            ),
            const SizedBox(height: 24),
            for (final entry in languages.entries) ...[
              Semantics(
                selected: selected == entry.key,
                button: true,
                child: Card(
                  color: selected == entry.key
                      ? AppColors.langBgSelected
                      : AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: selected == entry.key
                          ? AppColors.langBorderSelected
                          : AppColors.border,
                    ),
                  ),
                  child: ListTile(
                    key: ValueKey('language-${entry.key}'),
                    title: Text(
                      entry.value.$1,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: entry.value.$1 == entry.value.$2
                        ? null
                        : Text(entry.value.$2),
                    leading: Text(entry.key.toUpperCase()),
                    trailing: Icon(
                      selected == entry.key
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      color: AppColors.langAccentPrimary,
                    ),
                    onTap: () {
                      ref
                          .read(onboardingControllerProvider.notifier)
                          .selectLanguage(entry.key);
                      ref
                          .read(appLanguageProvider.notifier)
                          .setLanguage(entry.key);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              label: l10n.continueBtn,
              icon: Icons.arrow_forward_rounded,
              onPressed: () => context.push('/onboarding/role'),
            ),
          ],
        ),
      ),
    );
  }
}
