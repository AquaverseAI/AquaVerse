import '../../../shared/widgets/account_deletion_tile.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/config/mobile_policy.dart';
import '../../../core/config/environment_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/network/auth_api_service.dart';
import '../../../core/providers/data_providers.dart';
import '../../../core/storage/onboarding_flag_store.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/speaker_button.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  void _showFarmerDetailsDialog(
    BuildContext context,
    WidgetRef ref,
    bool isTamil,
  ) {
    final me = ref.read(meProvider).valueOrNull;
    final pond = ref.read(currentPondProvider).valueOrNull;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.person_pin_rounded,
                color: AppColors.langAccentPrimary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isTamil ? 'விவசாயி விவரங்கள்' : 'Farmer Details',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _DetailRow(
                  label: isTamil ? 'விவசாயி பெயர்' : 'Farmer Name',
                  value: me?.name ?? (isTamil ? 'விவசாயி' : 'Farmer'),
                ),
                const Divider(height: 12),
                _DetailRow(
                  label: isTamil ? 'பதிவு செய்யப்பட்ட எண்' : 'Registered Phone',
                  value: me?.phone ?? '—',
                ),
                const Divider(height: 12),
                _DetailRow(
                  label: isTamil ? 'குளத்தின் எண் (ID)' : 'Assigned Pond ID',
                  value: pond?.id ?? '—',
                ),
                const Divider(height: 12),
                _DetailRow(
                  label: isTamil ? 'பண்ணை அமைவிடம்' : 'Farm Location',
                  value: pond?.location ?? '—',
                ),
                const Divider(height: 12),
                _DetailRow(
                  label: isTamil ? 'வளர்ப்பு இனம்' : 'Culture Species',
                  value: pond?.species ?? '—',
                ),
                const Divider(height: 12),
                _DetailRow(
                  label: isTamil
                      ? 'குளத்து பரப்பளவு / ஆழம்'
                      : 'Pond Area / Depth',
                  value:
                      '${pond?.areaSqM?.toInt() ?? 0} m² / ${pond?.depthM ?? 0}m',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                isTamil ? 'மூடு' : 'Close',
                style: const TextStyle(
                  color: AppColors.langAccentPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showNotificationSettingsDialog(
    BuildContext context,
    WidgetRef ref,
    bool isTamil,
  ) {
    showDialog(
      context: context,
      builder: (context) {
        return Consumer(
          builder: (context, ref, child) {
            final pushNotif = ref.watch(pushNotifProvider);
            final alertPref = ref.watch(alertPrefProvider);
            final unit = ref.watch(selectedUnitProvider);

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  const Icon(
                    Icons.tune_rounded,
                    color: AppColors.langAccentPrimary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isTamil ? 'அறிவிப்பு அமைப்புகள்' : 'Preferences',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isTamil ? 'புஷ் அறிவிப்புகள்' : 'Push Notifications',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        isTamil
                            ? 'நேரலை எச்சரிக்கைகள் & ஆலோசனைகள்'
                            : 'Real-time alerts & advice',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      value: pushNotif,
                      activeTrackColor: AppColors.seaGreen,
                      onChanged: (v) =>
                          ref.read(pushNotifProvider.notifier).state = v,
                    ),
                    const Divider(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isTamil
                            ? 'எஸ்.எம்.எஸ் எச்சரிக்கைகள்'
                            : 'SMS Critical Alerts',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        isTamil
                            ? 'ஆக்சிஜன் குறைபாட்டிற்கான அவசர எஸ்.எம்.எஸ்'
                            : 'Direct SMS for hypoxia risk',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      value: alertPref,
                      activeTrackColor: AppColors.seaGreen,
                      onChanged: (v) =>
                          ref.read(alertPrefProvider.notifier).state = v,
                    ),
                    const Divider(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isTamil ? 'அளவீட்டு அலகு' : 'Units',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Row(
                            children: ['metric', 'imperial'].map((u) {
                              final selected = unit == u;
                              return GestureDetector(
                                onTap: () =>
                                    ref
                                            .read(selectedUnitProvider.notifier)
                                            .state =
                                        u,
                                child: Container(
                                  margin: const EdgeInsets.only(left: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.seaGreen
                                        : AppColors.background,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: selected
                                          ? AppColors.seaGreen
                                          : AppColors.border,
                                    ),
                                  ),
                                  child: Text(
                                    u == 'metric'
                                        ? (isTamil ? 'மெட்ரிக்' : 'metric')
                                        : (isTamil ? 'இம்பீரியல்' : 'imperial'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: selected
                                          ? Colors.white
                                          : AppColors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isTamil
                              ? 'அமைப்புகள் சேமிக்கப்பட்டன'
                              : 'Preferences updated successfully',
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  child: Text(
                    isTamil ? 'சரி' : 'Done',
                    style: const TextStyle(
                      color: AppColors.langAccentPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showLegalDialog(BuildContext context, WidgetRef ref, bool isTamil) {
    final policy = ref.read(mobilePolicyProvider);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isTamil ? 'தனியுரிமை மற்றும் விதிமுறைகள்' : 'Privacy & Terms',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isTamil
                    ? 'தரவு சாதனத்திலும் சேவையகத்திலும் சேமிக்கப்படுகிறது.'
                    : 'Farm records may be stored on this device and on the backend. Review the published policies before sharing sensitive data.',
              ),
              if (policy.valueOrNull?.privacy != null)
                TextButton(
                  onPressed: () => launchUrl(
                    policy.valueOrNull!.privacy!,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(
                    isTamil ? 'தனியுரிமைக் கொள்கை' : 'Privacy policy',
                  ),
                ),
              if (policy.valueOrNull?.terms != null)
                TextButton(
                  onPressed: () => launchUrl(
                    policy.valueOrNull!.terms!,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(
                    isTamil ? 'சேவை விதிமுறைகள்' : 'Terms of service',
                  ),
                ),
              if (policy.valueOrNull?.deletion != null)
                TextButton(
                  onPressed: () => launchUrl(
                    policy.valueOrNull!.deletion!,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(
                    isTamil
                        ? 'கணக்கு நீக்கக் கோரிக்கை'
                        : 'Request account deletion',
                  ),
                ),
              if (policy.valueOrNull?.privacy == null ||
                  policy.valueOrNull?.terms == null)
                Text(
                  isTamil
                      ? 'வெளியிடப்பட்ட கொள்கை இணைப்புகள் கிடைக்கவில்லை.'
                      : 'Published policy links are not configured or currently unavailable.',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(isTamil ? 'சரி' : 'Close'),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog(BuildContext context, bool isTamil) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: AppColors.langAccentPrimary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isTamil ? 'அக்வாவெர்ஸ் பற்றி' : 'About AquaVerse AI',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isTamil
                      ? 'அக்வாவெர்ஸ் AI கைபேசி தளம்'
                      : 'AquaVerse AI Mobile Client',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isTamil
                      ? '''பதிப்பு 1.2.0 (Foundation)
Drift மற்றும் Riverpod அடிப்படையிலான ஆஃப்லைன் செயல்திறன்.
மீன், இறால் விவசாயிகள் மற்றும் விரிவாக்க அலுவலர்களுக்காக உருவாக்கப்பட்டது.'''
                      : '''Production Build • v1.2.0 (Foundation)
Offline-first architecture with Drift and Riverpod.
Designed for aquaculture farmers and extension officers.''',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                isTamil ? 'சரி' : 'OK',
                style: const TextStyle(
                  color: AppColors.langAccentPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLang = ref.watch(appLanguageProvider);
    final isTamil = currentLang == 'ta';

    final me = ref.watch(meProvider).valueOrNull;
    final pond = ref.watch(currentPondProvider).valueOrNull;
    final rawName = me?.name ?? '';
    final farmerName = (rawName.isEmpty || rawName.toLowerCase() == 'farmer')
        ? (isTamil ? 'விவசாயி' : 'Farmer')
        : rawName;
    final pondId = pond?.id ?? '—';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: BackButton(
          color: AppColors.textPrimary,
          onPressed: () => context.go('/today'),
        ),
        title: Text(
          isTamil ? 'சுயவிவரம்' : 'Farmer Profile',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          SpeakerButton(
            textToSpeak: isTamil
                ? '$farmerName அவர்களின் சுயவிவரம். குளம் $pondId.'
                : 'Farmer Profile for $farmerName. Pond $pondId.',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTheme.pageMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Farmer Profile Header ─────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.gradient3DPrimary,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadowTier2,
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.2),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Center(
                      child: Text(
                        farmerName.isNotEmpty
                            ? farmerName[0].toUpperCase()
                            : 'F',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          farmerName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          me?.phone ?? '—',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.87),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${isTamil ? "குள எண்" : "Pond ID"}: $pondId · ${isTamil ? "செயலில்" : "Active"}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // ── Profile Menu ─────────────────────────────────────────────
            Text(
              isTamil ? 'கணக்கு மற்றும் அமைப்புகள்' : 'Account & Preferences',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),

            AppCard(
              child: Column(
                children: [
                  _MenuItem(
                    icon: Icons.person_rounded,
                    title: isTamil
                        ? 'எனது விவரங்கள் மற்றும் பண்ணை தகவல்'
                        : 'My Profile & Farm Info',
                    subtitle: isTamil
                        ? 'பதிவு செய்யப்பட்ட விவரங்கள் மற்றும் குளத்தின் விவரம்'
                        : 'View registered farmer details and pond spec',
                    onTap: () =>
                        _showFarmerDetailsDialog(context, ref, isTamil),
                  ),
                  const Divider(height: 1),
                  _MenuItem(
                    icon: Icons.water_rounded,
                    title: isTamil
                        ? 'எனது குளங்கள் மற்றும் வளர்ப்பு விவரங்கள்'
                        : 'My Ponds & Culture Data',
                    subtitle: isTamil
                        ? 'குளத்து அமைப்புகள் மற்றும் இருப்பு வரலாறு'
                        : 'View active pond specs and stocking history',
                    onTap: () => context.push('/ponds'),
                  ),
                  const Divider(height: 1),
                  _MenuItem(
                    icon: Icons.notifications_rounded,
                    title: isTamil
                        ? 'அறிவிப்புகள் மற்றும் ஆப் அமைப்புகள்'
                        : 'Notification & App Settings',
                    subtitle: isTamil
                        ? 'எச்சரிக்கைகள், எஸ்.எம்.எஸ் மற்றும் அலகுகளை நிர்வகிக்க'
                        : 'Manage alerts, SMS preferences & units',
                    onTap: () =>
                        _showNotificationSettingsDialog(context, ref, isTamil),
                  ),
                  const Divider(height: 1),
                  _MenuItem(
                    icon: Icons.language_rounded,
                    title: isTamil
                        ? 'ஆப் மொழி அமைப்புகள்'
                        : 'App Language Settings',
                    subtitle: isTamil
                        ? 'தமிழ் மற்றும் ஆங்கிலத் தனிப்பக்கங்கள்'
                        : 'Dedicated Tamil and English pages',
                    onTap: () => context.push('/settings/language'),
                  ),
                  const Divider(height: 1),
                  _MenuItem(
                    icon: Icons.help_rounded,
                    title: isTamil
                        ? 'உதவி மற்றும் ஆதரவு'
                        : 'Help & Escalation Support',
                    subtitle: isTamil
                        ? 'அலுவலரைத் தொடர்பு கொள்ள அல்லது உதவி எண்'
                        : 'Contact officer or call helpline',
                    onTap: () => context.push('/help'),
                  ),
                  const Divider(height: 1),
                  _MenuItem(
                    icon: Icons.privacy_tip_rounded,
                    title: isTamil
                        ? 'தனியுரிமைக் கொள்கை மற்றும் விதிமுறைகள்'
                        : 'Privacy Policy & Terms',
                    subtitle: isTamil
                        ? 'தரவு பாதுகாப்பு மற்றும் சேவை விதிமுறைகள்'
                        : 'Data handling, consent & service terms',
                    onTap: () => _showLegalDialog(context, ref, isTamil),
                  ),
                  const Divider(height: 1),
                  _MenuItem(
                    icon: Icons.info_rounded,
                    title: isTamil ? 'அக்வாவெர்ஸ் பற்றி' : 'About AquaVerse',
                    subtitle: isTamil
                        ? 'பதிப்பு 1.2.0 · தள விவரங்கள்'
                        : 'Version 1.2.0 · Platform specs',
                    onTap: () => _showAboutDialog(context, isTamil),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            if (!EnvironmentConfig.isDemoGuest)
              AccountDeletionTile(tamil: isTamil),
            // ── Sign Out ──────────────────────────────────────────────────
            SecondaryButton(
              label: EnvironmentConfig.isDemoGuest
                  ? (isTamil ? 'அமர்வை முடி' : 'End practice session')
                  : (isTamil ? 'வெளியேறு' : 'Sign Out'),
              icon: Icons.logout_rounded,
              onPressed: () async {
                await ref.read(authApiServiceProvider).logout();
                final store = await OnboardingFlagStore.create();
                await store.clearSession();
                if (context.mounted) {
                  // Direct to login screen (skip onboarding language/role selection)
                  context.go(
                    EnvironmentConfig.isDemoGuest ? '/' : '/onboarding/mobile',
                  );
                }
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.langAccentPrimary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.langAccentPrimary, size: 18),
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
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
