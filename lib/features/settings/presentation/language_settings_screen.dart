import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/providers/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/primary_button.dart';

/// Dedicated Language Settings Screen with separate Tamil and English pages.
///
/// Route: `/settings/language`
///
/// Features:
/// - Dedicated Tamil Page: 100% in Tamil (labels, descriptions, benefits, button).
/// - Dedicated English Page: 100% in English (labels, descriptions, benefits, button).
/// - When confirmed, the chosen language is persisted and the app navigates
///   directly to the Home screen (/today) with the new language applied completely.
class LanguageSettingsScreen extends ConsumerStatefulWidget {
  const LanguageSettingsScreen({super.key});

  @override
  ConsumerState<LanguageSettingsScreen> createState() =>
      _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState extends ConsumerState<LanguageSettingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    final currentLang = ref.read(appLanguageProvider);
    // Tab 0 = Tamil, Tab 1 = English
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: const [
        'ta',
        'en',
        'hi',
        'te',
      ].indexOf(currentLang).clamp(0, 3),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _applyLanguage(String code) async {
    await ref.read(appLanguageProvider.notifier).setLanguage(code);
    if (mounted) {
      final tokenStorage = ref.read(tokenStorageProvider);
      final role = await tokenStorage.getUserRole();
      if (mounted) {
        if (role == 'officer') {
          context.go('/officer/dashboard');
        } else {
          context.go('/today');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final l10n = lookupAppLocalizations(Locale(currentLang));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: BackButton(
          color: AppColors.textPrimary,
          onPressed: () async {
            if (context.canPop()) {
              context.pop();
            } else {
              final tokenStorage = ref.read(tokenStorageProvider);
              final role = await tokenStorage.getUserRole();
              if (context.mounted) {
                if (role == 'officer') {
                  context.go('/officer/dashboard');
                } else {
                  context.go('/today');
                }
              }
            }
          },
        ),
        title: Text(
          l10n.language,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              indicator: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.swatchTealDark, AppColors.swatchTealDeep],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.swatchTealDeep.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              labelColor: Colors.white,
              unselectedLabelColor: AppColors.textSecondary,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              tabs: const [
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('🇮🇳', style: TextStyle(fontSize: 16)),
                      SizedBox(width: 8),
                      Text('தமிழ்'),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('🇬🇧', style: TextStyle(fontSize: 16)),
                      SizedBox(width: 8),
                      Text('English'),
                      Tab(text: 'हिन्दी'),
                      Tab(text: 'తెలుగు'),
                    ],
                  ),
                ),
                Tab(text: 'हिन्दी'),
                Tab(text: 'తెలుగు'),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // ── SEPARATE TAMIL PAGE ──────────────────────────────────────────
          _TamilLanguagePage(
            isActive: currentLang == 'ta',
            onSelect: () => _applyLanguage('ta'),
          ),

          // ── SEPARATE ENGLISH PAGE ────────────────────────────────────────
          _EnglishLanguagePage(
            isActive: currentLang == 'en',
            onSelect: () => _applyLanguage('en'),
          ),
          _AdditionalLanguagePage(
            code: 'hi',
            onSelect: () => _applyLanguage('hi'),
          ),
          _AdditionalLanguagePage(
            code: 'te',
            onSelect: () => _applyLanguage('te'),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dedicated Tamil Language Page (100% in Tamil)
// ─────────────────────────────────────────────────────────────────────────────
class _TamilLanguagePage extends StatelessWidget {
  final bool isActive;
  final VoidCallback onSelect;

  const _TamilLanguagePage({required this.isActive, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tamil Header Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.swatchCyanTeal.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.swatchTealDeep.withValues(
                            alpha: 0.3,
                          ),
                        ),
                      ),
                      child: const Center(
                        child: Text(
                          'தமிழ்',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppColors.swatchTealDark,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'தமிழ் மொழித் தேர்வு',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'முழுமையான தமிழ் இடைமுகம்',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.seaGreen.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.seaGreen),
                        ),
                        child: const Text(
                          'செயலில்',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.seaGreen,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'தமிழைத் தேர்வு செய்தால், ஆப்பின் முகப்புத் திரை, குளத்துப் பரிசோதனை, AI ஆலோசனைகள் மற்றும் அறிவிப்புகள் அனைத்தும் முழுமையாக தமிழில் இயங்கும்.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Features in Tamil
          const Text(
            'தமிழ் மொழியின் சிறப்பம்சங்கள்',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),

          _buildFeatureTile(
            icon: Icons.agriculture_rounded,
            title: 'விவசாயிகளுக்கான எளிய தமிழ் நடை',
            subtitle:
                'மீன் மற்றும் இறால் வளர்ப்பிற்குத் தேவையான அனைத்து வார்த்தைகளும் எளிய நடையில்.',
          ),
          const SizedBox(height: 8),

          _buildFeatureTile(
            icon: Icons.record_voice_over_rounded,
            title: 'குரல் வழிகாட்டல் & AI உரையாடல்',
            subtitle:
                'உங்கள் கேள்விகளைத் தமிழில் கேட்கலாம். அக்வா AI தமிழிலேயே பதில் அளிக்கும்.',
          ),
          const SizedBox(height: 8),

          _buildFeatureTile(
            icon: Icons.notifications_active_rounded,
            title: 'உடனடி எச்சரிக்கைகள் & ஆலோசனைகள்',
            subtitle:
                'குளத்து நீர் தரம் மற்றும் ஆக்சிஜன் குறைபாடுகள் தமிழில் விவரிக்கப்படும்.',
          ),
          const SizedBox(height: 8),

          _buildFeatureTile(
            icon: Icons.offline_pin_rounded,
            title: 'ஆஃப்லைனிலும் செயல்படும்',
            subtitle:
                'இணையம் இல்லாதபோதும் அனைத்துத் தகவல்களும் தமிழில் சேமிக்கப்படும்.',
          ),
          const SizedBox(height: 28),

          // Primary Select CTA Button
          PrimaryButton(
            label: isActive
                ? 'முகப்புத் திரைக்குச் செல்'
                : 'தமிழைத் தேர்ந்தெடுத்து முகப்பிற்குச் செல்',
            icon: Icons.check_circle_rounded,
            onPressed: onSelect,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildFeatureTile({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.swatchCyanTeal.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: AppColors.swatchTealDark),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dedicated English Language Page (100% in English)
// ─────────────────────────────────────────────────────────────────────────────
class _EnglishLanguagePage extends StatelessWidget {
  final bool isActive;
  final VoidCallback onSelect;

  const _EnglishLanguagePage({required this.isActive, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // English Header Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.swatchCyanTeal.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.swatchTealDeep.withValues(
                            alpha: 0.3,
                          ),
                        ),
                      ),
                      child: const Center(
                        child: Text(
                          'EN',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: AppColors.swatchTealDark,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'English Language Selection',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Complete English user interface',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.seaGreen.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.seaGreen),
                        ),
                        child: const Text(
                          'Active',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.seaGreen,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Choosing English configures the home dashboard, pond inspections, AI farm advisories, and alert notifications completely in English.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Features in English
          const Text(
            'English Mode Features',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),

          _buildFeatureTile(
            icon: Icons.science_rounded,
            title: 'Technical Aquaculture Standards',
            subtitle:
                'Standard terminology for dissolved oxygen, pH, salinity, and biomass metrics.',
          ),
          const SizedBox(height: 8),

          _buildFeatureTile(
            icon: Icons.record_voice_over_rounded,
            title: 'Voice Assistant & AI Advisory',
            subtitle:
                'Voice-based interaction with Aqua AI with prompt spoken answers in English.',
          ),
          const SizedBox(height: 8),

          _buildFeatureTile(
            icon: Icons.crisis_alert_rounded,
            title: 'Hypoxia & Risk Alerts',
            subtitle:
                'Critical telemetry anomalies and aerator intervention alerts in English.',
          ),
          const SizedBox(height: 8),

          _buildFeatureTile(
            icon: Icons.offline_pin_rounded,
            title: '100% Offline Capability',
            subtitle:
                'All logs and cached insights sync reliably via local SQLite outbox.',
          ),
          const SizedBox(height: 28),

          // Primary Select CTA Button
          PrimaryButton(
            label: isActive
                ? 'Go to Home Dashboard'
                : 'Select English & Go to Home',
            icon: Icons.check_circle_rounded,
            onPressed: onSelect,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildFeatureTile({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.swatchCyanTeal.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: AppColors.swatchTealDark),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdditionalLanguagePage extends StatelessWidget {
  const _AdditionalLanguagePage({required this.code, required this.onSelect});
  final String code;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = lookupAppLocalizations(Locale(code));
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AppCard(
          child: Column(
            children: [
              Text(
                code == 'hi' ? 'हिन्दी' : 'తెలుగు',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(l10n.selectLanguageSubtitle, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text(
                code == 'hi'
                    ? 'कुछ स्क्रीन अभी अंग्रेज़ी या तमिल में दिखाई दे सकती हैं।'
                    : 'కొన్ని స్క్రీన్‌లు ఇంకా ఆంగ్లం లేదా తమిళంలో కనిపించవచ్చు。',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          label: l10n.confirm,
          onPressed: onSelect,
          icon: Icons.check_circle_rounded,
        ),
      ],
    );
  }
}
