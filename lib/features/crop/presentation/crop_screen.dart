import '../../../shared/widgets/data_screen_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/data_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/bottom_nav_bar.dart';

class CropScreen extends ConsumerWidget {
  const CropScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLang = ref.watch(appLanguageProvider);
    final pondAsync = ref.watch(currentPondProvider);
    final pond = pondAsync.valueOrNull;
    final logsAsync = ref.watch(pondLogsProvider);
    final logs = logsAsync.valueOrNull ?? const [];
    final eventsAsync = ref.watch(pondEventsProvider);
    final rawEvents = eventsAsync.valueOrNull ?? const [];

    if (pond == null ||
        logsAsync.hasError ||
        eventsAsync.hasError ||
        logsAsync.isLoading ||
        eventsAsync.isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(currentLang == 'ta' ? 'வளர்ப்பு' : 'Crop')),
        body: DataScreenState(
          loading:
              pondAsync.isLoading ||
              logsAsync.isLoading ||
              eventsAsync.isLoading,
          error:
              pondAsync.hasError || logsAsync.hasError || eventsAsync.hasError,
          emptyTitle: currentLang == 'ta'
              ? 'குளத் தகவல் இல்லை'
              : 'No pond selected',
          onRetry: () {
            ref.invalidate(currentPondProvider);
            ref.invalidate(pondLogsProvider);
            ref.invalidate(pondEventsProvider);
          },
        ),
      );
    }

    final pondId = pond.name;
    final species = pond.species ?? '—';
    final stockingDate = pond.stockingDate;
    final now = DateTime.now();
    final doc = stockingDate == null
        ? null
        : now.difference(stockingDate).inDays;
    final feedRecords = logs.where((l) => l.feedGivenKg != null).toList();
    final cumulativeFeed = feedRecords.isEmpty
        ? '—'
        : '${feedRecords.fold<double>(0, (sum, l) => sum + l.feedGivenKg!).toStringAsFixed(1)} kg';
    const unavailable = '—';

    final isTamil = currentLang == 'ta';

    // Timeline events
    final List<CropEvent> timeline;
    if (rawEvents.isNotEmpty) {
      timeline = rawEvents.map((e) {
        String label = e.type;
        String desc = e.summary;
        if (isTamil) {
          final t = e.type.toLowerCase();
          final s = e.summary.toLowerCase();
          if (t.contains('aerat') || s.contains('aerat')) {
            label = 'காற்றோட்டம்';
            desc = 'காற்றோட்டிகள் இயக்கப்பட்டன';
          } else if (t.contains('feed') || s.contains('feed')) {
            label = 'தீவனம்';
            desc = s.contains('morning')
                ? 'காலைத் தீவனம் வழங்கப்பட்டது'
                : 'தீவனம் வழங்கப்பட்டது';
          } else if (t.contains('probiotic') ||
              s.contains('probiotic') ||
              t.contains('treatment')) {
            label = 'நீர் மேலாண்மை';
            desc = 'நீர் புரோபயாடிக் இடப்பட்டது';
          } else if (t.contains('photo') || s.contains('photo')) {
            label = 'புகைப்படம்';
            desc = 'குளத்துப் புகைப்படம் சமர்ப்பிக்கப்பட்டது';
          }
        }
        return CropEvent(
          label: label,
          date: e.timestamp,
          description: desc,
          status: e.timestamp.isBefore(now)
              ? CropEventStatus.completed
              : CropEventStatus.upcoming,
        );
      }).toList();
    } else {
      timeline = [];
    }

    final docLabel = currentLang == 'ta'
        ? 'வளர்ப்பு நாட்கள்'
        : 'Days of Culture';
    final docVal = doc == null
        ? unavailable
        : currentLang == 'ta'
        ? '$doc நாட்கள்'
        : '$doc days';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go('/today')),
        title: Text(
          currentLang == 'ta'
              ? 'பயிர்ப் பருவம் — $pondId'
              : 'Crop / Cycle — $pondId',
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        actions: [
          IconButton(
            onPressed: () {
              final text =
                  'AquaVerse AI — Crop Summary\n'
                  'Pond: $pondId\n'
                  'Species: $species\n'
                  'DOC: $docVal\n'
                  'Recorded feed: $cumulativeFeed\n'
                  'FCR: unavailable\n'
                  'Expected Profit: unavailable';
              Clipboard.setData(ClipboardData(text: text));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    currentLang == 'ta'
                        ? 'பயிர்ப் பருவ விவரம் நகலெடுக்கப்பட்டது'
                        : 'Crop summary copied to clipboard',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.share_rounded, color: AppColors.textPrimary),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(currentPondProvider);
          ref.invalidate(pondLogsProvider);
          ref.invalidate(pondEventsProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Metrics grid ─────────────────────────────────────────────────
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.5,
                children: [
                  _MetricCard(
                    label: docLabel,
                    value: docVal,
                    icon: Icons.calendar_today_rounded,
                    color: AppColors.primary500,
                  ),
                  _MetricCard(
                    label: currentLang == 'ta'
                        ? 'மதிப்பிடப்பட்ட FCR'
                        : 'Est. FCR',
                    value: unavailable,
                    icon: Icons.bar_chart_rounded,
                    color: AppColors.primary700,
                  ),
                  _MetricCard(
                    label: currentLang == 'ta'
                        ? 'உற்பத்திச் செலவு/கிலோ'
                        : 'Cost/kg',
                    value: unavailable,
                    icon: Icons.account_balance_wallet_rounded,
                    color: AppColors.warning,
                  ),
                  _MetricCard(
                    label: currentLang == 'ta'
                        ? 'சந்தை விலை/கிலோ'
                        : 'Market Price/kg',
                    value: unavailable,
                    icon: Icons.trending_up_rounded,
                    color: AppColors.green600,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Expected Profit band ──────────────────────────────────────────
              AppCard(
                type: CardType.healthy,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.green600.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.currency_rupee_rounded,
                        color: AppColors.green600,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currentLang == 'ta'
                                ? 'எதிர்பார்க்கப்படும் லாபம்'
                                : 'Expected Profit',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              unavailable,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.green600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            currentLang == 'ta'
                                ? 'மதிப்பீடு — அறுவடை எடை மற்றும் சந்தை விலையைப் பொறுத்தது'
                                : 'Unavailable: verified harvest and price inputs required',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Additional metrics row ────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currentLang == 'ta'
                                ? 'மொத்தத் தீவனம்'
                                : 'Cumulative Feed',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              cumulativeFeed,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currentLang == 'ta'
                                ? 'எதிர்பார்க்கப்படும் அறுவடை'
                                : 'Expected Harvest',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              unavailable,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Timeline ──────────────────────────────────────────────────────
              Text(
                currentLang == 'ta'
                    ? 'பயிர்ப் பருவக் காலவரிசை'
                    : 'Crop Timeline',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              if (timeline.isEmpty)
                Text(
                  isTamil
                      ? 'பதிவுகள் கிடைக்கவில்லை'
                      : 'No recorded crop events',
                ),
              ...timeline.asMap().entries.map((e) {
                final isLast = e.key == timeline.length - 1;
                return _TimelineItem(
                  event: e.value,
                  isLast: isLast,
                  isTamil: isTamil,
                );
              }),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
      bottomNavigationBar: FarmerBottomNavBar(
        currentIndex: 4,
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
              context.go('/alerts');
              break;
            case 4:
              break;
          }
        },
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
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

class _TimelineItem extends StatelessWidget {
  final CropEvent event;
  final bool isLast;
  final bool isTamil;
  const _TimelineItem({
    required this.event,
    required this.isLast,
    this.isTamil = false,
  });

  @override
  Widget build(BuildContext context) {
    Color dotColor;
    IconData dotIcon;
    switch (event.status) {
      case CropEventStatus.completed:
        dotColor = AppColors.green600;
        dotIcon = Icons.check_circle_rounded;
        break;
      case CropEventStatus.active:
        dotColor = AppColors.primary500;
        dotIcon = Icons.radio_button_checked_rounded;
        break;
      case CropEventStatus.upcoming:
        dotColor = AppColors.borderStrong;
        dotIcon = Icons.radio_button_unchecked_rounded;
        break;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline line + dot
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Icon(dotIcon, color: dotColor, size: 20),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: AppColors.border,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: event.status == CropEventStatus.upcoming
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    event.description,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _dateLabel(event.date),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.primary500,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _dateLabel(DateTime d) {
    if (isTamil) {
      const taMonths = [
        'ஜன',
        'பிப்',
        'மார்',
        'ஏப்',
        'மே',
        'ஜூன்',
        'ஜூலை',
        'ஆக',
        'செப்',
        'அக்',
        'நவ',
        'டிச',
      ];
      return '${d.day} ${taMonths[d.month - 1]} ${d.year}';
    }
    return '${d.day} ${_months[d.month - 1]} ${d.year}';
  }

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
}
