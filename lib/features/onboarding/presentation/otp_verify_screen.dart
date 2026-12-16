import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/storage/onboarding_flag_store.dart';
import '../../../core/config/environment_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/onboarding_scaffold.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/speaker_button.dart';
import 'controllers/onboarding_controller.dart';
import '../../../l10n/app_localizations.dart';

/// OTP Verification Choreography Status Machine
enum OtpAnimState { filling, verifying, success, error }

/// Rebuilt OTP Verification Screen with:
/// - Zero overflow guarantee on any mobile screen width or device pixel ratio
/// - High-contrast black reading text (#031622) for effortless outdoor legibility
/// - Signature 5-swatch AquaVerse cyan-to-teal palette
/// - PrimaryButton with interactive Electric Cyan corner hover glow (#00FFFF)
/// - Complete Motion Choreography:
///   * Auto-trigger on final 6th digit
///   * Staggered 80ms cascade bounce with subtle rotation
///   * Animated left-to-right connector stroke trace
///   * Morph collapse into stacked badge
///   * Continuous looping radial pulse & verified badge
///   * Horizontal error shake
class OtpVerifyScreen extends ConsumerStatefulWidget {
  const OtpVerifyScreen({super.key});

  @override
  ConsumerState<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends ConsumerState<OtpVerifyScreen>
    with TickerProviderStateMixin {
  final List<TextEditingController> _controllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  OtpAnimState _animState = OtpAnimState.filling;

  // Animation Controllers
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  late AnimationController _cascadeController;
  late AnimationController _traceController;
  late AnimationController _collapseController;
  late AnimationController _glowController;

  @override
  void initState() {
    super.initState();

    // 1. Error Shake
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -12.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -12.0, end: 12.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 12.0, end: -12.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -12.0, end: 0.0), weight: 1),
    ]).animate(_shakeController);

    // 2. Cascade Bounce
    _cascadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    // 3. Connector Trace
    _traceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    // 4. Morph Collapse
    _collapseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    // 5. Continuous Looping Radial Glow Pulse
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
  }

  @override
  void dispose() {
    for (var c in _controllers) {
      c.dispose();
    }
    for (var f in _focusNodes) {
      f.dispose();
    }
    _shakeController.dispose();
    _cascadeController.dispose();
    _traceController.dispose();
    _collapseController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  String get _fullOtpCode => _controllers.map((c) => c.text).join();

  void _onDigitChanged(int index, String value) {
    if (_animState == OtpAnimState.verifying ||
        _animState == OtpAnimState.success) {
      return;
    }

    final digitsOnly = value.replaceAll(RegExp(r'\D'), '');

    if (digitsOnly.length > 1) {
      // Handle pasting multi-digit OTP code
      for (int i = 0; i < 6; i++) {
        if (i < digitsOnly.length) {
          _controllers[i].text = digitsOnly[i];
        } else {
          _controllers[i].clear();
        }
      }
      final nextIndex = digitsOnly.length >= 6 ? 5 : digitsOnly.length;
      if (digitsOnly.length >= 6) {
        _focusNodes[nextIndex].unfocus();
      } else {
        _focusNodes[nextIndex].requestFocus();
      }
    } else {
      // Single digit entry / backspace
      if (value.isNotEmpty) {
        if (index < 5) {
          _focusNodes[index + 1].requestFocus();
        } else {
          _focusNodes[index].unfocus();
        }
      } else {
        if (index > 0) {
          _focusNodes[index - 1].requestFocus();
        }
      }
    }

    final code = _fullOtpCode;
    ref.read(onboardingControllerProvider.notifier).setOtpCode(code);

    if (code.length == 6) {
      _startVerificationChoreography();
    }
  }

  void _triggerErrorFlow() async {
    if (!mounted) return;
    setState(() {
      _animState = OtpAnimState.error;
    });
    _shakeController.forward(from: 0.0);

    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) {
      setState(() {
        _animState = OtpAnimState.filling;
        for (var c in _controllers) {
          c.clear();
        }
        ref.read(onboardingControllerProvider.notifier).resetOtpInput();
        _focusNodes[0].requestFocus();
      });
    }
  }

  void _startVerificationChoreography() async {
    if (_animState == OtpAnimState.verifying ||
        _animState == OtpAnimState.success) {
      return;
    }

    setState(() {
      _animState = OtpAnimState.verifying;
    });

    try {
      // Step A: Cascade Bounce
      _cascadeController.forward(from: 0.0);
      await Future.delayed(const Duration(milliseconds: 250));

      // Step B: Connector Trace
      _traceController.forward(from: 0.0);
      await Future.delayed(const Duration(milliseconds: 450));

      // Step C: Trigger Backend Verification
      final controller = ref.read(onboardingControllerProvider.notifier);
      final success = await controller.verifyOtp();

      if (success) {
        // Step D: Morph Collapse
        await _collapseController.forward(from: 0.0);

        if (mounted) {
          setState(() {
            _animState = OtpAnimState.success;
          });
        }

        // Start continuous looping radial glow
        _glowController.repeat(reverse: true);

        // Persist verified onboarding state
        final flagStore = await OnboardingFlagStore.create();
        final state = ref.read(onboardingControllerProvider);
        final verifiedRole = state.verifiedRole;

        if (verifiedRole == null || verifiedRole.isEmpty) {
          _triggerErrorFlow();
          return;
        }

        await flagStore.setSelectedRole(verifiedRole);
        await flagStore.setSelectedLanguage(state.selectedLanguage);
        await flagStore.setMobileNumber(state.mobileNumber);
        await flagStore.setHasOnboarded(true);

        // Authoritative verified role routes to Officer Dashboard or Farmer Today
        final String nextRoute = verifiedRole == 'officer'
            ? '/officer/dashboard'
            : verifiedRole == 'farmer'
            ? '/today'
            : '/onboarding/role';

        // Brief delay to showcase success state before transition
        await Future.delayed(const Duration(milliseconds: 1400));
        if (mounted) {
          context.go(nextRoute);
        }
      } else {
        _triggerErrorFlow();
      }
    } catch (e) {
      _triggerErrorFlow();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onboardingControllerProvider);
    final l10n = lookupAppLocalizations(Locale(state.selectedLanguage));
    final (verified, secure) = switch (state.selectedLanguage) {
      'ta' => ('வெற்றிகரமாக சரிபார்க்கப்பட்டது', 'உங்கள் கணக்கு பாதுகாப்பானது'),
      'hi' => ('सत्यापन सफल', 'आपका खाता सुरक्षित है'),
      'te' => ('ధృవీకరణ విజయవంతమైంది', 'మీ ఖాతా సురక్షితంగా ఉంది'),
      _ => ('Verified successfully', 'Your account is secure'),
    };
    final formattedMobile = state.mobileNumber.length == 10
        ? '${state.mobileNumber.substring(0, 5)} ${state.mobileNumber.substring(5)}'
        : state.mobileNumber;

    const restBorderColor = AppColors.border;
    const focusBorderColor = AppColors.swatchTealDeep;

    return OnboardingScaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar Navigation
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppColors.textPrimary,
                    ),
                    onPressed: () => context.pop(),
                  ),
                  const Spacer(),
                  SpeakerButton(
                    languageCode: state.selectedLanguage,
                    textToSpeak: _animState == OtpAnimState.success
                        ? '$verified. $secure.'
                        : '${l10n.otpTitle}. ${l10n.otpSubtitle} +91 $formattedMobile.',
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),

            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final availableWidth = constraints.maxWidth;
                  final availableHeight = constraints.maxHeight;
                  // Dynamic box width ensuring ZERO overflow on narrow mobile screens (320-360dp)
                  final boxWidth = ((availableWidth - 72.0) / 6).clamp(
                    36.0,
                    50.0,
                  );
                  final boxHeight = (boxWidth * 1.25).clamp(46.0, 62.0);

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: math.max(0, availableHeight),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const SizedBox(height: 12),

                              // Animated Header Text Crossfade
                              AnimatedCrossFade(
                                duration: const Duration(milliseconds: 350),
                                crossFadeState:
                                    _animState == OtpAnimState.success
                                    ? CrossFadeState.showSecond
                                    : CrossFadeState.showFirst,
                                firstChild: Column(
                                  children: [
                                    Text(
                                      l10n.otpTitle,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors
                                            .textPrimary, // Crisp black text for reading
                                        letterSpacing: -0.4,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${l10n.otpSubtitle} +91 $formattedMobile',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              size: 18,
                                              color: AppColors.swatchTealDeep,
                                            ),
                                            onPressed: () => context.pop(),
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                secondChild: Column(
                                  children: [
                                    Text(
                                      verified,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.textPrimary,
                                        letterSpacing: -0.4,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      secure,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 28),

                              if (EnvironmentConfig.isDevelopment &&
                                  state.devOtp != null &&
                                  _animState == OtpAnimState.filling)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Text(
                                    'TEST ONLY — OTP: ${state.devOtp}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              // Central Choreography Motion Area
                              if (_animState != OtpAnimState.success)
                                AnimatedBuilder(
                                  animation: Listenable.merge([
                                    _shakeController,
                                    _cascadeController,
                                    _traceController,
                                    _collapseController,
                                  ]),
                                  builder: (context, child) {
                                    final collapseVal =
                                        _collapseController.value;

                                    return Transform.scale(
                                      scale: 1.0 - (collapseVal * 0.4),
                                      child: Opacity(
                                        opacity: (1.0 - collapseVal).clamp(
                                          0.0,
                                          1.0,
                                        ),
                                        child: Transform.translate(
                                          offset: Offset(
                                            _shakeAnimation.value,
                                            0,
                                          ),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: SizedBox(
                                              width: (boxWidth * 6) + 40,
                                              child: Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  // Layer 1: Trace Connector Lines CustomPainter
                                                  if (_animState ==
                                                      OtpAnimState.verifying)
                                                    Positioned.fill(
                                                      child: CustomPaint(
                                                        painter:
                                                            _ConnectorTracePainter(
                                                              progress:
                                                                  _traceController
                                                                      .value,
                                                              boxCount: 6,
                                                              boxWidth:
                                                                  boxWidth,
                                                            ),
                                                      ),
                                                    ),

                                                  // Layer 2: 6 Digit Boxes with Responsive Dynamic Sizing
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: List.generate(6, (
                                                      index,
                                                    ) {
                                                      final isError =
                                                          _animState ==
                                                          OtpAnimState.error;
                                                      final isFocused =
                                                          _focusNodes[index]
                                                              .hasFocus;

                                                      // Staggered cascade bounce math
                                                      double translateY = 0.0;
                                                      double rotateRad = 0.0;
                                                      if (_animState ==
                                                          OtpAnimState
                                                              .verifying) {
                                                        final startTime =
                                                            index * 0.12;
                                                        final endTime =
                                                            startTime + 0.40;
                                                        final t =
                                                            ((_cascadeController
                                                                            .value -
                                                                        startTime) /
                                                                    (endTime -
                                                                        startTime))
                                                                .clamp(
                                                                  0.0,
                                                                  1.0,
                                                                );
                                                        final bounceCurve = math
                                                            .sin(t * math.pi);
                                                        translateY =
                                                            -12.0 * bounceCurve;
                                                        rotateRad =
                                                            (index % 2 == 0
                                                                ? 0.05
                                                                : -0.05) *
                                                            bounceCurve;
                                                      }

                                                      return Transform.translate(
                                                        offset: Offset(
                                                          0,
                                                          translateY,
                                                        ),
                                                        child: Transform.rotate(
                                                          angle: rotateRad,
                                                          child: AnimatedContainer(
                                                            duration:
                                                                const Duration(
                                                                  milliseconds:
                                                                      180,
                                                                ),
                                                            width: boxWidth,
                                                            height: boxHeight,
                                                            decoration: BoxDecoration(
                                                              color:
                                                                  Colors.white,
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    12,
                                                                  ),
                                                              border: Border.all(
                                                                color: isError
                                                                    ? AppColors
                                                                          .critical
                                                                    : (isFocused ||
                                                                              _animState ==
                                                                                  OtpAnimState.verifying
                                                                          ? focusBorderColor
                                                                          : restBorderColor),
                                                                width:
                                                                    isError ||
                                                                        isFocused ||
                                                                        _animState ==
                                                                            OtpAnimState.verifying
                                                                    ? 2.0
                                                                    : 1.2,
                                                              ),
                                                              boxShadow: [
                                                                BoxShadow(
                                                                  color:
                                                                      isFocused ||
                                                                          _animState ==
                                                                              OtpAnimState.verifying
                                                                      ? AppColors
                                                                            .swatchCyanElectric
                                                                            .withValues(
                                                                              alpha: 0.28,
                                                                            )
                                                                      : Colors.black.withValues(
                                                                          alpha:
                                                                              0.03,
                                                                        ),
                                                                  blurRadius:
                                                                      isFocused
                                                                      ? 10
                                                                      : 6,
                                                                  offset:
                                                                      const Offset(
                                                                        0,
                                                                        2,
                                                                      ),
                                                                ),
                                                              ],
                                                            ),
                                                            child: TextField(
                                                              controller:
                                                                  _controllers[index],
                                                              focusNode:
                                                                  _focusNodes[index],
                                                              keyboardType:
                                                                  TextInputType
                                                                      .number,
                                                              textAlign:
                                                                  TextAlign
                                                                      .center,
                                                              readOnly:
                                                                  _animState ==
                                                                  OtpAnimState
                                                                      .verifying,
                                                              style: const TextStyle(
                                                                fontSize: 22,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                color: AppColors
                                                                    .textPrimary, // Crisp black text for reading
                                                              ),
                                                              inputFormatters: [
                                                                FilteringTextInputFormatter
                                                                    .digitsOnly,
                                                                LengthLimitingTextInputFormatter(
                                                                  6,
                                                                ),
                                                              ],
                                                              decoration: const InputDecoration(
                                                                border:
                                                                    InputBorder
                                                                        .none,
                                                                enabledBorder:
                                                                    InputBorder
                                                                        .none,
                                                                focusedBorder:
                                                                    InputBorder
                                                                        .none,
                                                                errorBorder:
                                                                    InputBorder
                                                                        .none,
                                                                focusedErrorBorder:
                                                                    InputBorder
                                                                        .none,
                                                                contentPadding:
                                                                    EdgeInsets
                                                                        .zero,
                                                              ),
                                                              onChanged: (value) =>
                                                                  _onDigitChanged(
                                                                    index,
                                                                    value,
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                      );
                                                    }),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                )
                              else
                                // Resolved Success State: Badge + Continuous Looping Glow
                                AnimatedBuilder(
                                  animation: _glowController,
                                  builder: (context, child) {
                                    final scale =
                                        1.0 +
                                        0.10 *
                                            math.sin(
                                              _glowController.value * math.pi,
                                            );
                                    final glowOpacity =
                                        0.35 -
                                        0.20 *
                                            math.sin(
                                              _glowController.value * math.pi,
                                            );

                                    return Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            // Looping Radial Glow Pulse
                                            Transform.scale(
                                              scale: scale * 1.35,
                                              child: Container(
                                                width: 84,
                                                height: 84,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: AppColors
                                                      .swatchCyanElectric
                                                      .withValues(
                                                        alpha: glowOpacity,
                                                      ),
                                                ),
                                              ),
                                            ),

                                            // Resolved Badge Shape with 5-swatch teal-to-green gradient
                                            Transform.scale(
                                              scale: scale,
                                              child: Container(
                                                width: 76,
                                                height: 76,
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(22),
                                                  gradient:
                                                      const LinearGradient(
                                                        colors: [
                                                          AppColors
                                                              .swatchTealDark,
                                                          AppColors
                                                              .swatchTealDeep,
                                                          Color(0xFF22C55E),
                                                        ],
                                                      ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: AppColors
                                                          .swatchTealDeep
                                                          .withValues(
                                                            alpha: 0.38,
                                                          ),
                                                      blurRadius: 18,
                                                      offset: const Offset(
                                                        0,
                                                        6,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                child: const Icon(
                                                  Icons.check_rounded,
                                                  size: 44,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 20),
                                        Text(
                                          verified,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.swatchTealDark,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),

                              if (_animState == OtpAnimState.error ||
                                  state.errorMessage != null) ...[
                                const SizedBox(height: 12),
                                Text(
                                  state.errorMessage ?? l10n.otpInvalid,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.critical,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],

                              const SizedBox(height: 24),

                              // Resend Link (Visible during filling state)
                              if (_animState == OtpAnimState.filling)
                                Center(
                                  child: state.resendCountdown > 0
                                      ? Text(
                                          l10n.resendIn(state.resendCountdown),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: AppColors.textMuted,
                                          ),
                                        )
                                      : TextButton(
                                          onPressed: () {
                                            ref
                                                .read(
                                                  onboardingControllerProvider
                                                      .notifier,
                                                )
                                                .sendOtp();
                                          },
                                          child: Text(
                                            l10n.resendOtp,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.swatchTealDeep,
                                            ),
                                          ),
                                        ),
                                ),
                            ],
                          ),

                          // Bottom Section: Primary Button
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(height: 24),
                              if (_animState != OtpAnimState.success)
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 360,
                                  ),
                                  child: PrimaryButton(
                                    label: l10n.verifyOtp,
                                    icon: Icons.check_circle_outline_rounded,
                                    isLoading:
                                        _animState == OtpAnimState.verifying,
                                    onPressed:
                                        (state.isOtpValid &&
                                            _animState == OtpAnimState.filling)
                                        ? _startVerificationChoreography
                                        : null,
                                    height: 52,
                                  ),
                                ),
                              const SizedBox(height: 24),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// CustomPainter that progressively draws an animated connecting line trace with responsive box geometry
class _ConnectorTracePainter extends CustomPainter {
  final double progress;
  final int boxCount;
  final double boxWidth;

  _ConnectorTracePainter({
    required this.progress,
    required this.boxCount,
    required this.boxWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0) return;

    final paint = Paint()
      ..color = AppColors.swatchCyanTeal
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final totalWidth = size.width;
    final step =
        (totalWidth - (boxWidth * boxCount)) / (boxCount - 1) + boxWidth;

    path.moveTo(boxWidth / 2, size.height / 2);
    for (int i = 1; i < boxCount; i++) {
      final x = (boxWidth / 2) + (i * step);
      final y = (size.height / 2) + (i % 2 == 0 ? 4 : -4);
      path.lineTo(x, y);
    }

    final pathMetrics = path.computeMetrics();
    for (final metric in pathMetrics) {
      final extractPath = metric.extractPath(0.0, metric.length * progress);
      canvas.drawPath(extractPath, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ConnectorTracePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.boxWidth != boxWidth;
  }
}
