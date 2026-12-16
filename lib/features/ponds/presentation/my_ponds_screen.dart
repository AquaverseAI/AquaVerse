import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/providers/data_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/data_screen_state.dart';

class MyPondsScreen extends ConsumerWidget {
  const MyPondsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLang = ref.watch(appLanguageProvider);
    final pondsAsync = ref.watch(allPondsProvider);
    final ponds = pondsAsync.valueOrNull ?? const [];

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(currentLang == 'ta' ? 'என் குளங்கள்' : 'My Ponds'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(allPondsProvider.future),
        child: pondsAsync.isLoading || pondsAsync.hasError || ponds.isEmpty
            ? DataScreenState(
                loading: pondsAsync.isLoading,
                error: pondsAsync.hasError,
                emptyTitle: currentLang == 'ta'
                    ? 'பதிவு செய்யப்பட்ட குளங்கள் இல்லை'
                    : 'No registered ponds',
                onRetry: () => ref.invalidate(allPondsProvider),
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: ponds.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final pond = ponds[i];
                  const statusColor = AppColors.textSecondary;
                  final statusLabel = currentLang == 'ta'
                      ? 'விவரம்'
                      : 'Details';

                  return AppCard(
                    onTap: () {
                      ref.read(currentPondIdProvider.notifier).state = pond.id;
                      context.push('/pond-details');
                    },
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.water_rounded,
                            color: statusColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pond.name,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                pond.location ?? "—",
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (pond.lastUpdated != null)
                                Text(
                                  currentLang == 'ta'
                                      ? 'புதுப்பிக்கப்பட்டது ${_timeAgo(pond.lastUpdated!, currentLang)}'
                                      : 'Updated ${_timeAgo(pond.lastUpdated!, currentLang)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: statusColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.textSecondary,
                          size: 18,
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }

  String _timeAgo(DateTime t, String lang) {
    final diff = DateTime.now().difference(t);
    if (diff.inMinutes < 60) {
      return lang == 'ta'
          ? '${diff.inMinutes} நிமிடம் முன்'
          : '${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return lang == 'ta'
          ? '${diff.inHours} மணி நேரம் முன்'
          : '${diff.inHours}h ago';
    }
    return lang == 'ta' ? '${diff.inDays} நாள் முன்' : '${diff.inDays}d ago';
  }
}
