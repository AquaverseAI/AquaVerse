import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../format.dart';
import 'common.dart';

/// Placeholders in the shape and place of what is on its way, so that nothing
/// jumps when it arrives. They never hold text or figures: a farmer must not
/// take one for a reading.
///
/// Saved data is there within a few frames. The placeholder fades in only after
/// that, so it is seen when there is really something to wait for.
class Loading extends StatefulWidget {
  const Loading({super.key, required this.child});

  final Widget child;

  @override
  State<Loading> createState() => _LoadingState();
}

class _LoadingState extends State<Loading> with SingleTickerProviderStateMixin {
  late final _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _light.stop();
    } else if (!_light.isAnimating) {
      _light.repeat();
    }
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Brighter than the blocks on either theme.
    final light = Theme.of(context).brightness == Brightness.light
        ? context.colors.surface.withValues(alpha: 0.55)
        : context.colors.onSurface.withValues(alpha: 0.14);
    return Semantics(
      label: context.l.updating,
      liveRegion: true,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 300),
        curve: const Interval(0.4, 1, curve: Curves.easeOut),
        builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
        child: RepaintBoundary(
          // Light passing over water, once every second and a half.
          child: AnimatedBuilder(
            animation: _light,
            builder: (_, child) => ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (area) => LinearGradient(
                colors: [light.withValues(alpha: 0), light, light.withValues(alpha: 0)],
                stops: const [0.35, 0.5, 0.65],
                transform: _Sweep(_light.value),
              ).createShader(area),
              child: child,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _Sweep extends GradientTransform {
  const _Sweep(this.at);

  final double at;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (at * 2 - 1), 0, 0);
}

/// One block of a placeholder. Without a [width] it takes [share] of the line.
class Bone extends StatelessWidget {
  const Bone({super.key, this.width, this.share = 1, this.height = 14, this.radius = 6});

  final double? width;
  final double share;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final block = DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: SizedBox(width: width ?? double.infinity, height: height),
    );
    return width != null || share == 1
        ? block
        : FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: share, child: block);
  }
}

/// Lines of text, the last one shorter, as a paragraph ends.
class _Lines extends StatelessWidget {
  const _Lines(this.shares);

  final List<double> shares;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, share) in shares.indexed) ...[
        if (i > 0) const SizedBox(height: 10),
        Bone(share: share),
      ],
    ],
  );
}

const _gap = SizedBox(height: 16);

/// The pond drawing: banks and an empty basin, without a water level.
class _Basin extends StatelessWidget {
  const _Basin();

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: ColoredBox(
      color: context.colors.surface,
      child: SizedBox(
        height: 150,
        width: double.infinity,
        child: CustomPaint(painter: _BasinPainter(context.colors.surfaceContainerHighest)),
      ),
    ),
  );
}

class _BasinPainter extends CustomPainter {
  const _BasinPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Size(width: w, height: h) = size;
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.24)
        ..lineTo(w * 0.12, h * 0.24)
        ..lineTo(w * 0.27, h * 0.84)
        ..lineTo(w * 0.73, h * 0.84)
        ..lineTo(w * 0.88, h * 0.24)
        ..lineTo(w, h * 0.24)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_BasinPainter old) => old.color != color;
}

/// The drawing, the oxygen figure with its status, and what it means.
class PondLoading extends StatelessWidget {
  const PondLoading({super.key, this.hasName = true});

  final bool hasName;

  @override
  Widget build(BuildContext context) => Loading(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _gap,
        if (hasName) ...[const Bone(width: 160, height: 26), const SizedBox(height: 14)],
        const _Basin(),
        _gap,
        const Row(
          children: [
            Bone(width: 132, height: 34, radius: 8),
            SizedBox(width: 12),
            Bone(width: 84, height: 28, radius: 8),
          ],
        ),
        const SizedBox(height: 12),
        const _Lines([0.6, 0.9]),
        _gap,
        const Bone(width: 200, height: 52, radius: 12),
      ],
    ),
  );
}

/// A pond page: the pond, then its table of readings.
class PondPageLoading extends StatelessWidget {
  const PondPageLoading({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    children: [PondLoading(hasName: false), SizedBox(height: 28), RowsLoading(count: 6)],
  );
}

/// A table or history: a name on the left, a value on the right.
class RowsLoading extends StatelessWidget {
  const RowsLoading({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Loading(
      child: Column(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const Divider(),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  Expanded(child: _Lines([0.45, 0.65])),
                  SizedBox(width: 12),
                  Bone(width: 72, height: 20),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// The axes of the oxygen chart. No line: that would look like readings.
class ChartLoading extends StatelessWidget {
  const ChartLoading({super.key});

  @override
  Widget build(BuildContext context) => Loading(
    child: SizedBox(
      height: 220,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < 5; i++)
            const Row(
              children: [
                Bone(width: 20, height: 10),
                SizedBox(width: 10),
                Expanded(child: Bone(height: 2, radius: 1)),
              ],
            ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Bone(width: 40, height: 10),
              Bone(width: 40, height: 10),
              Bone(width: 40, height: 10),
            ],
          ),
        ],
      ),
    ),
  );
}

/// A result in words: the forecast.
class TextLoading extends StatelessWidget {
  const TextLoading({super.key});

  @override
  Widget build(BuildContext context) => const Loading(child: _Lines([0.85, 0.55]));
}

/// Sent photos, each beside the readings of its moment.
class PhotosLoading extends StatelessWidget {
  const PhotosLoading({super.key});

  @override
  Widget build(BuildContext context) => const Panel(
    child: Loading(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Bone(width: 96, height: 96, radius: 10),
          SizedBox(width: 14),
          Expanded(child: _Lines([0.5, 1, 0.8])),
        ],
      ),
    ),
  );
}

/// Alerts, notifications and visits: a mark, a title and its text.
class PanelsLoading extends StatelessWidget {
  const PanelsLoading({super.key, this.count = 3});

  final int count;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < count; i++)
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Panel(
            child: Loading(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Bone(width: 24, height: 24, radius: 12),
                  SizedBox(width: 10),
                  Expanded(child: _Lines([0.7, 1, 0.4])),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

/// Ponds in a list, each with its small drawing.
class PondRowsLoading extends StatelessWidget {
  const PondRowsLoading({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < count; i++)
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Panel(
            child: Loading(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Bone(width: 84, height: 60, radius: 8),
                  SizedBox(width: 14),
                  Expanded(child: _Lines([0.6, 0.4, 0.75])),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

/// The officer's district: the status bar, the counts, then the ponds.
class OverviewLoading extends StatelessWidget {
  const OverviewLoading({super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Loading(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _gap,
            const Bone(height: 18),
            const SizedBox(height: 20),
            Wrap(
              spacing: 28,
              runSpacing: 14,
              children: [
                for (var i = 0; i < 5; i++)
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Bone(width: 36, height: 26),
                      SizedBox(height: 8),
                      Bone(width: 72, height: 12),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
      const PondRowsLoading(),
    ],
  );
}

/// The day of the crop, and its table.
class CropLoading extends StatelessWidget {
  const CropLoading({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Loading(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Bone(width: 140, height: 20),
            SizedBox(height: 36),
            Bone(width: 180, height: 40, radius: 8),
            SizedBox(height: 14),
            Bone(share: 0.8),
            SizedBox(height: 20),
          ],
        ),
      ),
      RowsLoading(count: 2),
    ],
  );
}

/// The photo page: the pond's name and the camera button.
class PhotoPageLoading extends StatelessWidget {
  const PhotoPageLoading({super.key});

  @override
  Widget build(BuildContext context) => const Loading(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Bone(width: 140, height: 20),
        SizedBox(height: 28),
        Bone(height: 52, radius: 12),
        SizedBox(height: 20),
        _Lines([1, 0.7]),
      ],
    ),
  );
}

/// The answer being written.
class AnswerLoading extends StatelessWidget {
  const AnswerLoading({super.key});

  @override
  Widget build(BuildContext context) => const Panel(child: Loading(child: _Lines([0.95, 1, 0.6])));
}
