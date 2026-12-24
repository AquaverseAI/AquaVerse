import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/data/parameters.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/format.dart';

/// Measured oxygen for three days against the species limit.
class OxygenChart extends StatelessWidget {
  const OxygenChart({super.key, required this.logs, required this.species, required this.now});

  final List<PondLog> logs;
  final Species species;
  final DateTime now;

  static const _span = Duration(hours: 72);

  /// A longer silence is a gap in the line, not a straight guess across it.
  static const _gap = Duration(hours: 8);

  @override
  Widget build(BuildContext context) {
    final start = now.subtract(_span);
    final points = [
      for (final log in logs)
        if (log.dissolvedOxygenMgl != null && log.recordedAt.isAfter(start)) log,
    ]..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    if (points.isEmpty) return Text(context.l.chartEmpty, style: context.texts.bodyMedium);

    double x(DateTime at) => at.difference(start).inMinutes / 60;
    final spots = <FlSpot>[];
    for (var i = 0; i < points.length; i++) {
      if (i > 0 && points[i].recordedAt.difference(points[i - 1].recordedAt) > _gap) {
        spots.add(FlSpot.nullSpot);
      }
      spots.add(FlSpot(x(points[i].recordedAt), points[i].dissolvedOxygenMgl!));
    }
    final top = [
      for (final p in points) p.dissolvedOxygenMgl!,
      species.oxygenLimit * 1.5,
    ].reduce(max);
    final small = context.texts.labelSmall!;
    final textScaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final lowest = points.map((p) => p.dissolvedOxygenMgl!).reduce(min);

    return Semantics(
      label:
          '${context.l.oxygenChart}: ${Parameter.oxygen.format(lowest)} – '
          '${Parameter.oxygen.format(points.map((p) => p.dissolvedOxygenMgl!).reduce(max))}. '
          '${context.l.limitLabel(trim(species.oxygenLimit))}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Above the chart: next to the line it would sit on the readings.
          Text(
            '- - ${context.l.limitLabel(trim(species.oxygenLimit))} mg/L',
            style: context.texts.bodySmall!.copyWith(color: context.aqua.critical),
          ),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: 72,
                minY: 0,
                maxY: top.ceilToDouble() + 1,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: 2,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: context.colors.outlineVariant, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 2,
                      reservedSize: 28,
                      getTitlesWidget: (v, meta) => v == meta.max
                          ? const SizedBox()
                          : Text(trim(v), style: small, textScaler: textScaler),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 24,
                      reservedSize: 28,
                      getTitlesWidget: (v, meta) => SideTitleWidget(
                        axisSide: meta.axisSide,
                        fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                        child: Text(
                          context.date(start.add(Duration(minutes: (v * 60).round()))),
                          style: small,
                          textScaler: textScaler,
                        ),
                      ),
                    ),
                  ),
                ),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: species.oxygenLimit,
                      color: context.aqua.critical,
                      strokeWidth: 1.5,
                      dashArray: [5, 4],
                    ),
                  ],
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipColor: (_) => context.colors.secondary,
                    getTooltipItems: (touched) => [
                      for (final t in touched)
                        LineTooltipItem(
                          '${Parameter.oxygen.format(t.y)}\n'
                          '${context.dateTime(start.add(Duration(minutes: (t.x * 60).round())))}',
                          small.copyWith(color: context.colors.onSecondary),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    color: context.colors.primary,
                    barWidth: 2,
                    dotData: FlDotData(show: points.length < 14),
                  ),
                ],
              ),
              duration: Duration.zero,
            ),
          ),
        ],
      ),
    );
  }
}
