import 'dart:math' as math;
import 'package:flutter/material.dart';

/// AquaVerse's restrained motion system. Water contours, not decorative UI images.
abstract final class Tidal {
  static const ink = Color(0xFF082D36);
  static const deep = Color(0xFF06242F);
  static const teal = Color(0xFF007C78);
  static const mint = Color(0xFF83E5D1);
  static const paper = Color(0xFFF3F8F6);
  static const line = Color(0xFFD9E7E3);
  static ThemeData theme(ThemeData base) {
    final type = base.textTheme.apply(
      fontFamily: 'Roboto',
      bodyColor: ink,
      displayColor: ink,
    );
    return base.copyWith(
      textTheme: type,
      scaffoldBackgroundColor: paper,
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: paper,
        foregroundColor: ink,
        titleTextStyle: const TextStyle(
          fontFamily: 'Roboto',
          color: ink,
          fontWeight: FontWeight.w700,
          fontSize: 20,
        ),
      ),
      cardTheme: base.cardTheme.copyWith(
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: line),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: teal,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class TidalPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const TidalPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
  });
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Stack(
      children: [
        Positioned.fill(child: CustomPaint(painter: _WaterPainter(0.72))),
        Padding(padding: padding, child: child),
      ],
    ),
  );
}

class TidalEntrance extends StatelessWidget {
  final Widget child;
  final int order;
  const TidalEntrance({super.key, required this.child, this.order = 0});
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + order.clamp(0, 5) * 75),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - v)),
          child: child,
        ),
      ),
    );
  }
}

/// Single finite logo reveal. No always-running animation on the dashboard.
class TidalSplash extends StatefulWidget {
  final Widget child;
  const TidalSplash({super.key, required this.child});
  @override
  State<TidalSplash> createState() => _TidalSplashState();
}

class _TidalSplashState extends State<TidalSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  bool finished = false, started = false;
  @override
  void initState() {
    super.initState();
    _motion =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1450),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => finished = true);
          }
        });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      finished = true;
    } else {
      _motion.forward();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (finished) return widget.child;
    return Scaffold(
      backgroundColor: Tidal.deep,
      body: AnimatedBuilder(
        animation: _motion,
        builder: (context, _) {
          final p = _motion.value;
          final reveal = Curves.easeOutCubic.transform(
            (p * 1.6).clamp(0.0, 1.0),
          );
          final words = Curves.easeOut.transform(
            ((p - .25) * 2.2).clamp(0.0, 1.0),
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _WaterPainter(p)),
              SafeArea(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: .85 + .15 * reveal,
                        child: Opacity(
                          opacity: reveal,
                          child: const TidalMark(size: 116),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Opacity(
                        opacity: words,
                        child: Column(
                          children: [
                            const Text(
                              'AquaVerse AI',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 34,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'SMART AQUACULTURE',
                              style: TextStyle(
                                color: Tidal.mint.withValues(alpha: .9),
                                fontSize: 12,
                                letterSpacing: 3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class TidalMark extends StatelessWidget {
  final double size;
  const TidalMark({super.key, this.size = 54});
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _MarkPainter()),
  );
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.scale(s / 100);
    final path = Path()
      ..moveTo(9, 78)
      ..cubicTo(23, 58, 38, 15, 51, 15)
      ..cubicTo(63, 15, 70, 47, 83, 50)
      ..cubicTo(90, 53, 94, 48, 97, 44)
      ..cubicTo(90, 75, 70, 79, 53, 62)
      ..cubicTo(43, 51, 38, 51, 29, 63)
      ..cubicTo(19, 77, 13, 82, 9, 78)
      ..close();
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFCCFFF4), Color(0xFF42D3C4), Color(0xFF087D9E)],
      ).createShader(const Rect.fromLTWH(0, 0, 100, 100));
    canvas.drawPath(path, paint);
    canvas.drawPath(
      Path()
        ..moveTo(18, 83)
        ..cubicTo(44, 59, 51, 76, 68, 82)
        ..cubicTo(80, 87, 91, 79, 97, 72),
      Paint()
        ..color = Tidal.mint
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _WaterPainter extends CustomPainter {
  final double phase;
  _WaterPainter(this.phase);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF176B72), Color(0xFF0A3947), Tidal.deep],
          stops: [0, .47, 1],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(.85, -.85),
          radius: 1.1,
          colors: [Tidal.mint.withValues(alpha: .21), Colors.transparent],
        ).createShader(rect),
    );
    for (var i = 0; i < 9; i++) {
      final path = Path();
      for (var x = 0.0; x <= size.width + 8; x += 8) {
        final y =
            size.height * (.62 + i * .055) +
            math.sin(x / size.width * math.pi * 2 + phase * 2 + i * .22) *
                size.height *
                .07;
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Tidal.mint.withValues(alpha: .12),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaterPainter oldDelegate) =>
      oldDelegate.phase != phase;
}
