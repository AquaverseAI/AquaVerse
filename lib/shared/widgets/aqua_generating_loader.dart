import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// AquaGeneratingLoader — FAANG-grade generative AI motion loader.
/// Ported from React styled-components with exact CSS keyframe parity:
/// - 180x180 px circular containment with ambient aquatic glow
/// - loader-rotate 2s linear infinite rotating gradient box-shadow ring
/// - loader-letter-anim staggered wave text animation for English ("Generating...")
///   and Tamil ("பதிலளிக்கிறது...")
class AquaGeneratingLoader extends StatefulWidget {
  final bool isTamil;
  final double size;

  const AquaGeneratingLoader({
    super.key,
    this.isTamil = false,
    this.size = 180,
  });

  @override
  State<AquaGeneratingLoader> createState() => _AquaGeneratingLoaderState();
}

class _AquaGeneratingLoaderState extends State<AquaGeneratingLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<String> get _letters {
    if (widget.isTamil) {
      // Natural grapheme clusters for Tamil "பதிலளிக்கிறது..."
      return ['ப', 'தி', 'ல', 'ளி', 'க்', 'கி', 'ற', 'து', '·', '·', '·'];
    }
    return ['G', 'e', 'n', 'e', 'r', 'a', 't', 'i', 'n', 'g', '.', '.', '.'];
  }

  @override
  Widget build(BuildContext context) {
    final letters = _letters;
    final scaleFactor = widget.size / 180.0;

    return Center(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // ── Background Ambient Radial Glow ─────────────────────────────
            Container(
              width: widget.size * 0.92,
              height: widget.size * 0.92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.swatchCyanTeal.withValues(alpha: 0.15),
                    AppColors.swatchTealDeep.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.65, 1.0],
                ),
              ),
            ),

            // ── Rotating Glowing Inset Ring (loader-rotate keyframe) ────────
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final angle = _controller.value * math.pi * 2;
                return Transform.rotate(
                  angle: angle,
                  child: CustomPaint(
                    size: Size(widget.size, widget.size),
                    painter: _AquaRotatingRingPainter(
                      progress: _controller.value,
                    ),
                  ),
                );
              },
            ),

            // ── Center Staggered Wave Letters (loader-letter-anim) ─────────
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(letters.length, (i) {
                    // Stagger: 0.08s per letter
                    final delay = (i * 0.08);
                    final shifted = (_controller.value - delay) % 1.0;
                    final progress = shifted < 0 ? shifted + 1.0 : shifted;

                    double opacity = 0.38;
                    double scale = 1.0;
                    double translateY = 0.0;

                    // loader-letter-anim keyframe reproduction:
                    // 0% - 20%: opacity 0.38 -> 1.0, scale 1.0 -> 1.25, translateY 0 -> -3.5
                    // 20% - 40%: opacity 1.0 -> 0.65, scale 1.25 -> 1.0, translateY -3.5 -> 0
                    // 40% - 100%: opacity 0.38, scale 1.0, translateY 0
                    if (progress <= 0.20) {
                      final t = progress / 0.20;
                      opacity = 0.38 + (1.0 - 0.38) * t;
                      scale = 1.0 + 0.25 * t;
                      translateY = -3.5 * t * scaleFactor;
                    } else if (progress <= 0.40) {
                      final t = (progress - 0.20) / 0.20;
                      opacity = 1.0 - (1.0 - 0.65) * t;
                      scale = 1.25 - 0.25 * t;
                      translateY = -3.5 * (1.0 - t) * scaleFactor;
                    } else {
                      opacity = 0.38;
                      scale = 1.0;
                      translateY = 0.0;
                    }

                    return Transform.translate(
                      offset: Offset(0, translateY),
                      child: Transform.scale(
                        scale: scale,
                        child: Opacity(
                          opacity: opacity.clamp(0.0, 1.0),
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 1.0 * scaleFactor),
                            child: Text(
                              letters[i],
                              style: TextStyle(
                                fontSize: (widget.isTamil ? 13.5 : 15.0) * scaleFactor,
                                fontWeight: FontWeight.w600,
                                color: AppColors.swatchTealDeep,
                                letterSpacing: 0.5,
                                shadows: [
                                  Shadow(
                                    color: AppColors.swatchCyanTeal.withValues(alpha: opacity * 0.8),
                                    blurRadius: 8 * scaleFactor,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom painter that replicates the multi-layer inset box-shadow rotating animation:
/// 0 10px 20px 0 #fff inset, 0 20px 30px 0 #22D3EE inset, 0 60px 60px 0 #0D9488 inset
class _AquaRotatingRingPainter extends CustomPainter {
  final double progress;

  _AquaRotatingRingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 4;

    // Outer rotating gradient track
    final sweepGradient = SweepGradient(
      colors: [
        Colors.white.withValues(alpha: 0.95),
        const Color(0xFF22D3EE), // Vivid Cyan
        const Color(0xFF14B8A6), // SeaGreen
        const Color(0xFF0D9488), // Deep Teal
        const Color(0xFF042F2E).withValues(alpha: 0.2), // Dark Navy
        Colors.white.withValues(alpha: 0.95),
      ],
      stops: const [0.0, 0.25, 0.55, 0.80, 0.92, 1.0],
    );

    final trackPaint = Paint()
      ..shader = sweepGradient.createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    // Inner blurred glow stroke (simulating inset box-shadow)
    final glowPaint = Paint()
      ..shader = SweepGradient(
        colors: [
          Colors.white.withValues(alpha: 0.4),
          const Color(0xFF22D3EE).withValues(alpha: 0.5),
          const Color(0xFF0D9488).withValues(alpha: 0.3),
          Colors.transparent,
        ],
        stops: const [0.0, 0.4, 0.75, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius - 6))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.0);

    canvas.drawCircle(center, radius - 4, glowPaint);
  }

  @override
  bool shouldRepaint(covariant _AquaRotatingRingPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
