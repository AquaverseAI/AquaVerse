import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/data_providers.dart';
import '../../../core/repositories/alert_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/data_screen_state.dart';
import '../../../shared/widgets/blind_state_banner.dart';
import '../../../shared/widgets/bottom_nav_bar.dart';
import '../../../shared/widgets/speaker_button.dart';

// ── Providers ─────────────────────────────────────────────────────────────────
final alertsTabProvider = StateProvider<int>((ref) => 0);

class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alertsAsync = ref.watch(alertsListProvider);
    final alerts = alertsAsync.valueOrNull ?? const [];
    final tabIdx = ref.watch(alertsTabProvider);
    final currentLang = ref.watch(appLanguageProvider);

    final tabs = currentLang == 'ta'
        ? ['அனைத்தும்', 'அவசியம்', 'கவனம்', 'தகவல்']
        : ['All', 'Critical', 'Attention', 'Info'];

    List<AlertItem> filtered;
    switch (tabIdx) {
      case 1:
        filtered = alerts
            .where((a) => a.severityEnum == AlertSeverity.high)
            .toList();
        break;
      case 2:
        filtered = alerts
            .where((a) => a.severityEnum == AlertSeverity.warning)
            .toList();
        break;
      case 3:
        filtered = alerts
            .where((a) => a.severityEnum == AlertSeverity.low)
            .toList();
        break;
      default:
        filtered = alerts;
    }

    // Check for any suppression reason
    final hasSuppression = alerts.any((a) => a.hasSuppressionReason);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go('/today')),
        title: Text(
          AppTranslations.getText('alerts', currentLang),
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final unacked = alerts.where((a) => !a.acknowledged).toList();
              for (final a in unacked) {
                await ref.read(alertRepositoryProvider).acknowledgeAlert(a.id);
              }
              ref.invalidate(alertsListProvider);
            },
            child: Text(
              currentLang == 'ta' ? 'அனைத்தும் சரி' : 'Mark all read',
              style: const TextStyle(fontSize: 12, color: AppColors.primary500),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Blind state banner ───────────────────────────────────────────────
          if (hasSuppression)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: BlindStateBanner(
                suppressionReason:
                    'Some alerts are suppressed due to data gaps.',
              ),
            ),

          // ── Filter tabs ──────────────────────────────────────────────────────
          Container(
            color: AppColors.surface,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: tabs.asMap().entries.map((e) {
                  final isActive = e.key == tabIdx;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () =>
                          ref.read(alertsTabProvider.notifier).state = e.key,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.primary500
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isActive
                                ? AppColors.primary500
                                : AppColors.border,
                          ),
                        ),
                        child: Text(
                          e.value,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isActive
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: isActive
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // ── Alert list ───────────────────────────────────────────────────────
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.refresh(alertsListProvider.future),
              child:
                  alertsAsync.isLoading ||
                      alertsAsync.hasError ||
                      filtered.isEmpty
                  ? DataScreenState(
                      loading: alertsAsync.isLoading,
                      error: alertsAsync.hasError,
                      emptyTitle: currentLang == 'ta'
                          ? 'இந்த வகையில் எச்சரிக்கைகள் இல்லை'
                          : 'No alerts in this category',
                      onRetry: () => ref.invalidate(alertsListProvider),
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => _AlertCard(
                        alert: filtered[i],
                        currentLang: currentLang,
                        onAck: () async {
                          await ref
                              .read(alertRepositoryProvider)
                              .acknowledgeAlert(filtered[i].id);
                          ref.invalidate(alertsListProvider);
                        },
                        onFeedback: (fb) async {
                          await ref
                              .read(alertRepositoryProvider)
                              .sendFeedback(filtered[i].id, fb);
                          ref.invalidate(alertsListProvider);
                        },
                      ),
                    ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: FarmerBottomNavBar(
        currentIndex: 3,
        onTap: (i) {
          switch (i) {
            case 0:
              context.go('/today');
              break;
            case 1:
              context.go('/log');
              break;
            case 2:
              context.go('/ask');
              break;
            case 3:
              break;
            case 4:
              context.go('/crop');
              break;
          }
        },
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  final AlertItem alert;
  final String currentLang;
  final VoidCallback onAck;
  final ValueChanged<AlertFeedback> onFeedback;

  const _AlertCard({
    required this.alert,
    required this.currentLang,
    required this.onAck,
    required this.onFeedback,
  });

  @override
  Widget build(BuildContext context) {
    final isTamil = currentLang == 'ta';
    Color severityColor;
    String severityLabel;
    IconData severityIcon;
    CardType type;

    switch (alert.severityEnum) {
      case AlertSeverity.high:
        severityColor = AppColors.critical;
        severityLabel = isTamil ? 'அவசியம்' : 'CRITICAL';
        severityIcon = Icons.error_rounded;
        type = CardType.critical;
        break;
      case AlertSeverity.warning:
        severityColor = AppColors.warning;
        severityLabel = isTamil ? 'கவனம்' : 'ATTENTION';
        severityIcon = Icons.warning_rounded;
        type = CardType.standard;
        break;
      case AlertSeverity.low:
        severityColor = AppColors.primary500;
        severityLabel = isTamil ? 'தகவல்' : 'INFO';
        severityIcon = Icons.info_rounded;
        type = CardType.info;
        break;
    }

    String title = alert.title;
    String description = alert.description;
    String what = alert.what;
    String why = alert.why;
    String action = alert.action;

    if (isTamil) {
      if (alert.alertType == 'do_drop_warning' ||
          alert.title.contains('Oxygen')) {
        title = 'கரைந்த ஆக்சிஜன் எச்சரிக்கை அறிவிப்பு';
        description =
            'இரவு நேர ஆக்சிஜன் அளவு 4.4 mg/L வரை குறைய வாய்ப்புள்ளது. காற்றோட்டிகள் இயங்குவதை உறுதிசெய்யவும்.';
        what =
            'இரவு நேர ஆக்சிஜன் அளவு இயல்பான 5.0 mg/L-ஐ விடக் குறைந்து வருகிறது.';
        why = 'இரவு நேர பாசிகளின் சுவாசம் மற்றும் அதிக இருப்பு அடர்த்தி.';
        action = 'காற்றோட்டிகளை உடனே இயக்கவும்; காலை வரை தீவனத்தை குறைக்கவும்.';
      } else if (alert.alertType == 'feed_adjustment' ||
          alert.title.contains('Feed')) {
        title = 'தீவனத் தட்டு சுத்தமாக உள்ளது — நல்ல பசி';
        description =
            'காலை வைத்த தீவனம் முழுவதும் உட்கொள்ளப்பட்டுள்ளது. குளத்தின் அனைத்துப் பகுதிகளிலும் சுறுசுறுப்பான இயக்கம் உள்ளது.';
        what = 'தீவனத் தட்டில் எஞ்சிய தீவனம் இல்லை.';
        why = 'சீரான நீர் வெப்பநிலை மற்றும் சிறந்த செரிமானம்.';
        action =
            'அடுத்த வேளைக்கு பரிந்துரைக்கப்பட்ட 5% கூடுதல் தீவனம் வழங்கலாம்.';
      } else {
        why = 'நீர் அளவுருக்கள் பரிந்துரைக்கப்பட்ட வரம்பைத் தாண்டின.';
        action = 'குளத்தின் நிலையை ஆய்வு செய்து ஆலோசனைகளைப் பின்பற்றவும்.';
      }
    }

    return AppCard(
      type: alert.acknowledged ? CardType.standard : type,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: severityColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(severityIcon, color: severityColor, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      severityLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: severityColor,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                _timeAgo(alert.timestamp, isTamil),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              SpeakerButton(textToSpeak: '$title. $description'),
            ],
          ),
          const SizedBox(height: 8),

          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),

          // Low confidence badge
          if (alert.isLowConfidence) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.warningSurface,
                border: Border.all(color: AppColors.warningBorder),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isTamil
                    ? 'குறைந்த துல்லியம் — குறைந்த தரவு'
                    : 'Low confidence — limited data',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.warning,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],

          const Divider(height: 16),

          // What / Why / Action
          _AlertDetail(
            label: isTamil ? 'என்ன நிகழ்ந்தது' : 'What happened',
            text: what,
          ),
          const SizedBox(height: 4),
          _AlertDetail(label: isTamil ? 'காரணம்' : 'Why', text: why),
          const SizedBox(height: 4),
          _AlertDetail(
            label: isTamil ? 'தேவையான நடவடிக்கை' : 'Recommended action',
            text: action,
            bold: true,
          ),
          const SizedBox(height: 10),

          // Action buttons row
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                // Feedback: thumbs up/down
                _FeedbackButton(
                  icon: Icons.thumb_up_outlined,
                  activeIcon: Icons.thumb_up_rounded,
                  label: isTamil ? 'இது சரி' : 'This was right',
                  isActive: alert.feedback == AlertFeedback.correct,
                  color: AppColors.green600,
                  onTap: () => onFeedback(AlertFeedback.correct),
                ),
                const SizedBox(width: 6),
                _FeedbackButton(
                  icon: Icons.thumb_down_outlined,
                  activeIcon: Icons.thumb_down_rounded,
                  label: isTamil ? 'இது தவறு' : 'This was wrong',
                  isActive: alert.feedback == AlertFeedback.incorrect,
                  color: AppColors.critical,
                  onTap: () => onFeedback(AlertFeedback.incorrect),
                ),
                const SizedBox(width: 12),
                // Acknowledge
                if (!alert.acknowledged)
                  TextButton(
                    onPressed: onAck,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                    ),
                    child: Text(
                      isTamil ? 'புரிந்தது' : 'Got it',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primary500,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Call Officer button for critical alerts
          if (alert.severityEnum == AlertSeverity.high) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {},
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.critical,
                  backgroundColor: AppColors.criticalSurface,
                  side: const BorderSide(color: AppColors.criticalBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                ),
                icon: const Icon(Icons.phone_rounded, size: 14),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    isTamil ? 'அலுவலரை அழை' : 'Call Officer',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _timeAgo(DateTime t, bool isTamil) {
    final diff = DateTime.now().difference(t);
    if (diff.inMinutes < 60) {
      return isTamil ? '${diff.inMinutes} நிமி முன்' : '${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return isTamil ? '${diff.inHours} மணி முன்' : '${diff.inHours}h ago';
    }
    return isTamil ? '${diff.inDays} நாள் முன்' : '${diff.inDays}d ago';
  }
}

class _AlertDetail extends StatelessWidget {
  final String label;
  final String text;
  final bool bold;
  const _AlertDetail({
    required this.label,
    required this.text,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textPrimary,
              fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _FeedbackButton extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final Color color;
  final VoidCallback onTap;

  const _FeedbackButton({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: isActive ? color.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: isActive ? color : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isActive ? activeIcon : icon,
              size: 14,
              color: isActive ? color : AppColors.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: isActive ? color : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
