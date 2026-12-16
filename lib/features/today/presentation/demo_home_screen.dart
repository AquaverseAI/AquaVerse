import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/providers/data_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/bottom_nav_bar.dart';
import '../../../shared/widgets/tidal_design.dart';

/// Public cloud practice workspace. Real API data, no invented metrics.
class DemoHomeScreen extends ConsumerWidget {
  const DemoHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(appLanguageProvider);
    String t(String en, String ta, String hi, String te) => switch (lang) {
      'ta' => ta,
      'hi' => hi,
      'te' => te,
      _ => en,
    };
    final ponds = ref.watch(allPondsProvider);
    final logs = ref.watch(pondLogsProvider);
    final alerts = ref.watch(alertsListProvider);
    final theme = Theme.of(context);
    final labels = [
      (
        Icons.water_rounded,
        t('My ponds', 'என் குளங்கள்', 'मेरे तालाब', 'నా చెరువులు'),
        t(
          'View your practice pond',
          'பயிற்சி குளத்தைப் பார்க்கவும்',
          'अभ्यास तालाब देखें',
          'అభ్యాస చెరువు చూడండి',
        ),
        '/ponds',
      ),
      (
        Icons.edit_note_rounded,
        t('Pond check', 'குளப் பதிவு', 'तालाब जाँच', 'చెరువు తనిఖీ'),
        t(
          'Record a practice reading',
          'பயிற்சி அளவைப் பதிவு செய்யவும்',
          'अभ्यास रीडिंग दर्ज करें',
          'అభ్యాస రీడింగ్ నమోదు చేయండి',
        ),
        '/log',
      ),
      (
        Icons.notifications_none_rounded,
        t('Alerts', 'எச்சரிக்கைகள்', 'सूचनाएँ', 'హెచ్చరికలు'),
        t(
          'Review saved alerts',
          'எச்சரிக்கைகளைப் பார்க்கவும்',
          'सूचनाएँ देखें',
          'హెచ్చరికలు చూడండి',
        ),
        '/alerts',
      ),
      (
        Icons.calendar_today_outlined,
        t('Crop', 'பயிர்', 'फसल', 'పంట'),
        t('View crop information', 'பயிர் தகவல்', 'फसल जानकारी', 'పంట సమాచారం'),
        '/crop',
      ),
      (
        Icons.translate_rounded,
        t('Language', 'மொழி', 'भाषा', 'భాష'),
        t(
          'Change your language',
          'மொழியை மாற்றவும்',
          'भाषा बदलें',
          'భాష మార్చండి',
        ),
        '/settings/language',
      ),
      (
        Icons.help_outline_rounded,
        t('Help', 'உதவி', 'मदद', 'సహాయం'),
        t(
          'Explore the help center',
          'உதவி மையம்',
          'सहायता केंद्र',
          'సహాయ కేంద్రం',
        ),
        '/help',
      ),
    ];
    Future<void> refresh() async {
      ref.invalidate(allPondsProvider);
      ref.invalidate(pondLogsProvider);
      ref.invalidate(alertsListProvider);
      try {
        await ref.read(allPondsProvider.future);
      } catch (_) {}
    }

    Widget metric(String title, AsyncValue<List<dynamic>> value) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              child: Text(
                key: ValueKey(
                  value.valueOrNull?.length ?? (value.isLoading ? -1 : -2),
                ),
                value.when(
                  data: (v) => v.length.toString(),
                  loading: () => '…',
                  error: (_, _) => '—',
                ),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(title, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'AquaVerse AI',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.background,
        actions: [
          IconButton(
            tooltip: t('Profile', 'சுயவிவரம்', 'प्रोफ़ाइल', 'ప్రొఫైల్'),
            onPressed: () => context.push('/profile'),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              TidalEntrance(
                child: TidalPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          TidalMark(size: 38),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'AQUAVERSE / TODAY',
                              style: TextStyle(
                                color: Tidal.mint,
                                letterSpacing: 1.5,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Text(
                        t(
                          'Your farm at a glance',
                          'உங்கள் பண்ணை ஒரு பார்வை',
                          'आपके फार्म की झलक',
                          'మీ చెరువు ఒక చూపులో',
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 29,
                          fontWeight: FontWeight.w700,
                          height: 1.18,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        t(
                          'Practice workspace · No real farm data',
                          'பயிற்சி இடம் · உண்மை தரவு இல்லை',
                          'अभ्यास क्षेत्र · वास्तविक डेटा नहीं',
                          'అభ్యాస స్థలం · నిజమైన డేటా లేదు',
                        ),
                        style: const TextStyle(
                          color: Color(0xFFC9ECE8),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Tidal.mint,
                          foregroundColor: Tidal.deep,
                        ),
                        onPressed: () => context.push('/log'),
                        icon: const Icon(Icons.add),
                        label: Text(
                          t(
                            'Record a check',
                            'பதிவு செய்',
                            'जाँच दर्ज करें',
                            'తనిఖీ నమోదు చేయండి',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  metric(t('Ponds', 'குளங்கள்', 'तालाब', 'చెరువులు'), ponds),
                  const SizedBox(width: 8),
                  metric(t('Logs', 'பதிவுகள்', 'रिकॉर्ड', 'నమోదులు'), logs),
                  const SizedBox(width: 8),
                  metric(
                    t('Alerts', 'எச்சரிக்கை', 'सूचनाएँ', 'హెచ్చరికలు'),
                    alerts,
                  ),
                ],
              ),
              if (ponds.hasError || logs.hasError || alerts.hasError)
                ListTile(
                  leading: const Icon(Icons.cloud_off_outlined),
                  title: Text(
                    t(
                      'Some data could not load',
                      'சில தரவு கிடைக்கவில்லை',
                      'कुछ डेटा उपलब्ध नहीं है',
                      'కొంత డేటా అందుబాటులో లేదు',
                    ),
                  ),
                  trailing: IconButton(
                    onPressed: refresh,
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Retry',
                  ),
                ),
              const SizedBox(height: 22),
              Text(
                t(
                  'Quick actions',
                  'விரைவு செயல்கள்',
                  'त्वरित कार्य',
                  'త్వరిత చర్యలు',
                ),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              for (final item in labels)
                TidalEntrance(
                  order: 2,
                  child: Card(
                    child: ListTile(
                      leading: Icon(item.$1, color: AppColors.primary700),
                      title: Text(
                        item.$2,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(item.$3),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(item.$4),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: Text(
                    t('Ask Aqua AI', 'அக்வா AI', 'आक्वा AI', 'ఆక్వా AI'),
                  ),
                  subtitle: Text(
                    t(
                      'AI is not available in this cloud test.',
                      'இந்த சோதனையில் AI இல்லை.',
                      'इस परीक्षण में AI उपलब्ध नहीं है।',
                      'ఈ పరీక్షలో AI అందుబాటులో లేదు.',
                    ),
                  ),
                  trailing: const Icon(Icons.info_outline),
                  onTap: () => context.push('/ask'),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: FarmerBottomNavBar(
        currentIndex: 0,
        onTap: (i) =>
            context.go(['/today', '/log', '/ask', '/alerts', '/crop'][i]),
      ),
    );
  }
}
