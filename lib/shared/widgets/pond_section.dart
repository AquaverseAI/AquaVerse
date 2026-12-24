import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/data/parameters.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../format.dart';

/// A pond cut open: earth banks, a depth gauge, and water standing at the
/// oxygen level. The dashed line is the limit for the species. Without a recent
/// reading there is no water at all, so "not known" cannot pass for "fine".
class PondSection extends StatelessWidget {
  const PondSection({
    super.key,
    required this.summary,
    required this.now,
    this.height = 150,
    this.showLabels = true,
  });

  final PondSummary summary;
  final DateTime now;
  final double height;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    final species = Species.of(summary.pond.species);
    final reading = summary.latest[Parameter.oxygen.key];
    final isFresh =
        reading != null && now.difference(reading.recordedAt) <= PondSummary.freshFor;
    // Twice the limit fills the pond.
    final level = isFresh ? (reading.value / (species.oxygenLimit * 2)).clamp(0.04, 1.0) : 0.0;
    final status = !isFresh
        ? PondStatus.unknown
        : reading.value < species.oxygenLimit
            ? PondStatus.critical
            : PondStatus.good;
    final still = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      image: true,
      label: isFresh
          ? '${context.l.oxygen} ${Parameter.oxygen.format(reading.value)}, '
              '${context.l.limitLabel(trim(species.oxygenLimit))}'
          : '${context.l.oxygen}: ${context.l.statusUnknown}',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? level : 0, end: level),
        duration: still ? Duration.zero : const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _SectionPainter(
            level: value,
            colors: context.aqua,
            lineColor: context.colors.onSurface,
            lowOxygen: status == PondStatus.critical,
            limitLabel: showLabels ? context.l.limitLabel(trim(species.oxygenLimit)) : null,
            labelStyle: context.texts.labelSmall!.copyWith(color: context.colors.onSurface),
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
          ),
        ),
      ),
    );
  }
}

class _SectionPainter extends CustomPainter {
  const _SectionPainter({
    required this.level,
    required this.colors,
    required this.lineColor,
    required this.lowOxygen,
    required this.limitLabel,
    required this.labelStyle,
    required this.textScaler,
  });

  final double level;
  final AquaColors colors;
  final Color lineColor;
  final bool lowOxygen;
  final String? limitLabel;
  final TextStyle labelStyle;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final slope = min(w * 0.16, h * 0.7);
    const crest = 10.0;
    final top = h * 0.12, bottom = h - 8;
    final depth = bottom - top;

    // Inside of the banks.
    final left = slope * 0.35, right = w - left;
    final basin = Path()
      ..moveTo(left, top)
      ..lineTo(left + slope, bottom)
      ..lineTo(right - slope, bottom)
      ..lineTo(right, top)
      ..close();

    canvas.drawPath(
      Path()
        ..moveTo(0, h)
        ..lineTo(0, top - 2)
        ..lineTo(left - crest * 0.2, top - 2)
        ..lineTo(left + slope, bottom)
        ..lineTo(right - slope, bottom)
        ..lineTo(right + crest * 0.2, top - 2)
        ..lineTo(w, top - 2)
        ..lineTo(w, h)
        ..close(),
      Paint()..color = colors.earth,
    );

    canvas.save();
    canvas.clipPath(basin);
    if (level > 0) {
      final surface = bottom - depth * level;
      final shallow = lowOxygen ? colors.critical.withValues(alpha: 0.45) : colors.water;
      final deep = lowOxygen ? colors.critical : colors.waterDeep;
      canvas.drawRect(
        Rect.fromLTRB(0, surface, w, bottom),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [shallow, deep],
          ).createShader(Rect.fromLTRB(0, surface, w, bottom)),
      );
      canvas.drawLine(
        Offset(0, surface),
        Offset(w, surface),
        Paint()
          ..color = lineColor.withValues(alpha: 0.55)
          ..strokeWidth = 1.5,
      );
    } else {
      // Dry: hatching instead of water.
      final hatch = Paint()
        ..color = colors.unknown.withValues(alpha: 0.35)
        ..strokeWidth = 1.2;
      for (var x = -h; x < w; x += 14) {
        canvas.drawLine(Offset(x, bottom), Offset(x + depth, top), hatch);
      }
    }
    canvas.restore();

    // Gauge board standing in the pond.
    final gauge = left + slope + 14;
    final ink = Paint()
      ..color = lineColor
      ..strokeWidth = 2;
    canvas.drawLine(Offset(gauge, top - 6), Offset(gauge, bottom), ink);
    for (var i = 0; i <= 8; i++) {
      final y = bottom - depth * i / 8;
      canvas.drawLine(Offset(gauge, y), Offset(gauge + (i.isEven ? 10 : 6), y), ink);
    }

    // Species limit, at half depth by construction.
    final limit = bottom - depth / 2;
    final dash = Paint()
      ..color = lineColor
      ..strokeWidth = 1.5;
    for (var x = gauge + 14; x < right - slope / 2; x += 9) {
      canvas.drawLine(Offset(x, limit), Offset(x + 5, limit), dash);
    }
    if (limitLabel != null) {
      final text = TextPainter(
        text: TextSpan(text: limitLabel, style: labelStyle),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      final box = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          right - slope / 2 - text.width - 20,
          limit - text.height / 2 - 2,
          text.width + 12,
          text.height + 4,
        ),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        box,
        Paint()..color = labelStyle.color!.computeLuminance() > 0.5
            ? const Color(0xFF0E2A3A)
            : Colors.white,
      );
      text.paint(canvas, Offset(box.left + 6, box.top + 2));
    }
  }

  @override
  bool shouldRepaint(_SectionPainter old) =>
      old.level != level ||
      old.lowOxygen != lowOxygen ||
      old.colors != colors ||
      old.limitLabel != limitLabel ||
      old.lineColor != lineColor;
}
