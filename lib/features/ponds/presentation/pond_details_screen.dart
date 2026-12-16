import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/providers/data_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/data_screen_state.dart';
import '../../../shared/widgets/staleness_badge.dart';

class PondDetailsScreen extends ConsumerStatefulWidget {
  const PondDetailsScreen({super.key});

  @override
  ConsumerState<PondDetailsScreen> createState() => _PondDetailsScreenState();
}

class _PondDetailsScreenState extends ConsumerState<PondDetailsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final isTamil = currentLang == 'ta';
    final currentPondAsync = ref.watch(currentPondProvider);
    final pond = currentPondAsync.valueOrNull;
    if (pond == null) {
      return Scaffold(
        appBar: AppBar(),
        body: DataScreenState(
          loading: currentPondAsync.isLoading,
          error: currentPondAsync.hasError,
          emptyTitle: isTamil ? 'குளத் தகவல் இல்லை' : 'No pond selected',
          onRetry: () => ref.invalidate(currentPondProvider),
        ),
      );
    }
    final logsAsync = ref.watch(pondLogsProvider);
    final logs = logsAsync.valueOrNull ?? const [];
    final latestLog = logs.isNotEmpty ? logs.first : null;

    final ph = latestLog?.ph;
    final dissolvedOxygen = latestLog?.dissolvedOxygen;
    final temperature = latestLog?.temperature;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverAppBar(
            pinned: true,
            expandedHeight: 160,
            backgroundColor: AppColors.deepNavy,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                color: AppColors.deepNavy,
                padding: const EdgeInsets.fromLTRB(16, 60, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            pond.name,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pond.name,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                    Text(
                      pond.location ?? '',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              title: Text(
                pond.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: AppColors.brightMint,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white60,
              tabs: [
                Tab(text: isTamil ? 'சுருக்கம்' : 'Summary'),
                Tab(text: isTamil ? 'வரைபடங்கள்' : 'Charts'),
                Tab(text: isTamil ? 'பதிவுகள்' : 'Logs'),
              ],
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            // ── Summary tab ──────────────────────────────────────────────────
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  StalenessBadge(
                    syncedAt: pond.lastUpdated,
                    language: currentLang,
                  ),
                  const SizedBox(height: 12),

                  // Pond info
                  AppCard(
                    child: Column(
                      children: [
                        _InfoRow(
                          isTamil ? 'வளர்ப்பு இனம்' : 'Species',
                          pond.species ?? '—',
                        ),
                        const Divider(height: 1),
                        _InfoRow(
                          isTamil ? 'பரப்பளவு' : 'Area',
                          '${pond.areaSqM?.toInt() ?? 0} m²',
                        ),
                        const Divider(height: 1),
                        _InfoRow(
                          isTamil ? 'ஆழம்' : 'Depth',
                          '${pond.depthM ?? 0} m',
                        ),
                        const Divider(height: 1),
                        _InfoRow(
                          isTamil ? 'லைனர் வகை' : 'Liner Type',
                          pond.linerType ?? '—',
                        ),
                        const Divider(height: 1),
                        _InfoRow(
                          isTamil ? 'நீர் ஆதாரம்' : 'Water Source',
                          pond.waterSource ?? '—',
                        ),
                        const Divider(height: 1),
                        _InfoRow(
                          isTamil
                              ? 'இருப்பு வைக்கப்பட்ட தேதி'
                              : 'Stocking Date',
                          pond.stockingDate == null
                              ? '—'
                              : _dateStr(pond.stockingDate!),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Current parameters
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isTamil ? 'தற்போதைய அளவீடுகள்' : 'Current Parameters',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _ParamDisc(
                              label: 'pH',
                              value: ph?.toStringAsFixed(1) ?? '—',
                              color: AppColors.seaGreen,
                            ),
                            _ParamDisc(
                              label: 'DO',
                              value: dissolvedOxygen == null
                                  ? '—'
                                  : '${dissolvedOxygen.toStringAsFixed(1)} mg/L',
                              color:
                                  dissolvedOxygen == null ||
                                      dissolvedOxygen < 4.0
                                  ? AppColors.critical
                                  : AppColors.success,
                            ),
                            _ParamDisc(
                              label: isTamil ? 'வெப்பநிலை' : 'Temp',
                              value: temperature == null
                                  ? '—'
                                  : '${temperature.toStringAsFixed(1)}°C',
                              color: AppColors.aqua,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Charts tab ────────────────────────────────────────────────────
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isTamil ? '7 நாள் ஆக்சிஜன் போக்கு' : '7-Day DO Trend',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppCard(
                    child: SizedBox(
                      height: 160,
                      child: LineChart(
                        LineChartData(
                          minY: 0,
                          gridData: const FlGridData(show: false),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                interval: 3,
                                reservedSize: 24,
                                getTitlesWidget: (v, _) => Text(
                                  v.toInt().toString(),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (v, _) {
                                  final days = logs
                                      .where((l) => l.dissolvedOxygen != null)
                                      .take(7)
                                      .toList()
                                      .reversed
                                      .map(
                                        (l) =>
                                            '${l.loggedAt.day}/${l.loggedAt.month}',
                                      )
                                      .toList();
                                  final i = v.toInt();
                                  if (i < 0 || i >= days.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return Text(
                                    days[i],
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppColors.textSecondary,
                                    ),
                                  );
                                },
                                reservedSize: 16,
                              ),
                            ),
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              spots: logs
                                  .where((l) => l.dissolvedOxygen != null)
                                  .take(7)
                                  .toList()
                                  .reversed
                                  .toList()
                                  .asMap()
                                  .entries
                                  .map(
                                    (e) => FlSpot(
                                      e.key.toDouble(),
                                      e.value.dissolvedOxygen!,
                                    ),
                                  )
                                  .toList(),
                              isCurved: true,
                              color: AppColors.seaGreen,
                              barWidth: 2.5,
                              dotData: const FlDotData(show: false),
                              belowBarData: BarAreaData(
                                show: true,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    AppColors.seaGreen.withValues(alpha: 0.15),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isTamil ? '7 நாள் pH போக்கு' : '7-Day pH Trend',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppCard(
                    child: SizedBox(
                      height: 120,
                      child: LineChart(
                        LineChartData(
                          minY: 0,
                          gridData: const FlGridData(show: false),
                          borderData: FlBorderData(show: false),
                          titlesData: const FlTitlesData(show: false),
                          lineBarsData: [
                            LineChartBarData(
                              spots: logs
                                  .where((l) => l.ph != null)
                                  .take(7)
                                  .toList()
                                  .reversed
                                  .toList()
                                  .asMap()
                                  .entries
                                  .map(
                                    (e) =>
                                        FlSpot(e.key.toDouble(), e.value.ph!),
                                  )
                                  .toList(),
                              isCurved: true,
                              color: AppColors.aqua,
                              barWidth: 2.5,
                              dotData: const FlDotData(show: false),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Logs tab ──────────────────────────────────────────────────────
            logs.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'No logs recorded yet for this pond.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: logs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final l = logs[i];
                      return AppCard(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.seaGreen.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.edit_note_rounded,
                                color: AppColors.seaGreen,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Log — ${_dateStr(l.loggedAt)}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Feed: ${(l.feedGivenKg ?? 0).toStringAsFixed(1)} kg · DO: ${(l.dissolvedOxygen ?? 0).toStringAsFixed(1)} mg/L · Mortalities: ${l.mortalityCount ?? 0}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ],
        ),
      ),
    );
  }

  String _dateStr(DateTime d) => '${d.day}/${d.month}/${d.year}';
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ParamDisc extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _ParamDisc({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.1),
          border: Border.all(color: color.withValues(alpha: 0.3), width: 2),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(4.0),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value.split(' ')[0],
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
    ],
  );
}
