import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/services/log_service.dart';
import 'package:app/services/sound_service.dart';
import 'package:app/theme/app_theme.dart';

class SpinningWheelWidget extends StatefulWidget {
  final List<WheelCandidate> candidates;
  final bool isSpinning;
  final VoidCallback onSpinTriggered;
  final ValueChanged<WheelCandidate> onWinnerSelected;
  final double? latitude;
  final double? longitude;
  final String? locationName;
  final VoidCallback? onLocationTap;

  const SpinningWheelWidget({
    super.key,
    required this.candidates,
    required this.isSpinning,
    required this.onSpinTriggered,
    required this.onWinnerSelected,
    this.latitude,
    this.longitude,
    this.locationName,
    this.onLocationTap,
  });

  @override
  State<SpinningWheelWidget> createState() => SpinningWheelWidgetState();
}

class SpinningWheelWidgetState extends State<SpinningWheelWidget>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _pointerController;
  late AnimationController _haloController;
  late AnimationController _chargeController;
  late Animation<double> _animation;
  double _currentAngle = 0;
  int _lastTickSlice = -1;
  int? _winningSliceIndex;
  bool _isCharging = false;
  int _chargeStartTime = 0;
  int _lastHapticChargeMs = 0;
  double _lastPointerX = 0.0;
  double _lastPointerY = 0.0;
  int _lastPointerTime = 0;
  double _dragVelocity = 0.0;

  bool get isCharging => _isCharging;
  double get chargeProgress => _chargeController.value;

  @override
  void initState() {
    super.initState();
    _animation = const AlwaysStoppedAnimation(0.0);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5500),
      animationBehavior: AnimationBehavior.preserve,
    );

    _pointerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      animationBehavior: AnimationBehavior.preserve,
    );

    _haloController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      animationBehavior: AnimationBehavior.preserve,
    );

    _chargeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
      animationBehavior: AnimationBehavior.preserve,
    );

    _chargeController.addListener(() {
      setState(() {});
      if (_isCharging) {
        final elapsed = (_chargeController.value * 2600).toInt();
        final interval = (300 - _chargeController.value * 220).toInt();
        if (elapsed - _lastHapticChargeMs >= interval) {
          _lastHapticChargeMs = elapsed;
          HapticFeedback.lightImpact();
        }
      }
    });

    _controller.addListener(() {
      setState(() {
        _currentAngle = _animation.value;
      });
      _checkHapticTick();
    });

    _controller.addStatusListener((status) {
      LogService.instance.info('WHEEL', 'Status: $status, val=${_controller.value}, angle=$_currentAngle');
      if (status == AnimationStatus.completed) {
        _determineWinner();
      }
    });
  }

  void _checkHapticTick() {
    if (widget.candidates.isEmpty) return;
    final sliceCount = widget.candidates.length;
    final sliceAngle = (2 * math.pi) / sliceCount;
    final currentSlice = (_currentAngle / sliceAngle).floor();
    final hapticInterval = sliceCount > 50 ? 5 : (sliceCount > 24 ? 2 : 1);
    if (currentSlice != _lastTickSlice && (currentSlice % hapticInterval == 0)) {
      _lastTickSlice = currentSlice;
      HapticFeedback.selectionClick();
      SoundService.instance.playTick();
      _pointerController.forward(from: 0.0);
    }
  }

  void _determineWinner() {
    if (widget.candidates.isEmpty) return;
    final sliceCount = widget.candidates.length;
    final sliceAngle = (2 * math.pi) / sliceCount;

    // The top pointer sits at angle -pi/2 (or 3*pi/2).
    // Normalize angle to [0, 2*pi]
    double normalized = (math.pi * 3 / 2 - _currentAngle) % (2 * math.pi);
    if (normalized < 0) normalized += 2 * math.pi;

    final winnerIndex = (normalized / sliceAngle).floor() % sliceCount;
    LogService.instance.info('WHEEL', '_determineWinner: index=$winnerIndex, title=${widget.candidates[winnerIndex].title}, angle=$_currentAngle');
    setState(() {
      _winningSliceIndex = winnerIndex;
    });
    HapticFeedback.mediumImpact();
    SoundService.instance.stopRolling();
    SoundService.instance.playSettle();
    SoundService.instance.playWin();
    _haloController.repeat(reverse: true);
    widget.onWinnerSelected(widget.candidates[winnerIndex]);
  }

  void spin({double power = 0.0}) {
    LogService.instance.info('WHEEL', 'spin() called: candidates=${widget.candidates.length}, isAnimating=${_controller.isAnimating}');
    if (widget.candidates.length < 2 || _controller.isAnimating) return;
    final random = math.Random();
    final sliceCount = widget.candidates.length;
    final sliceAngle = (2 * math.pi) / sliceCount;

    // Target the center 70% of a randomly selected wedge to avoid border ambiguity
    final winIdx = random.nextInt(sliceCount);
    final wedgeCenterOffset = (winIdx + 0.5 + (random.nextDouble() - 0.5) * 0.7) * sliceAngle;

    setState(() {
      _winningSliceIndex = null;
    });
    _haloController.stop();

    SoundService.instance.playWhoosh();
    SoundService.instance.startRolling();

    final clampedPower = power.clamp(0.0, 1.0);
    // Scales extra rotations: 5 full revolutions base, up to 9 full revolutions at max power
    final baseExtra = 5 + (clampedPower * 4).toInt();
    final extraSpins = (baseExtra + random.nextInt(2)) * 2 * math.pi;
    final desiredNorm = (math.pi * 3 / 2 - wedgeCenterOffset);
    final currentNorm = _currentAngle % (2 * math.pi);
    var delta = (desiredNorm - currentNorm) % (2 * math.pi);
    if (delta < 0) delta += 2 * math.pi;
    final targetAngle = _currentAngle + extraSpins + delta;

    // Minimum spin duration is 5.5s, scaling to 8.0s at full power
    final durationMs = (5500 + clampedPower * 2500).toInt();
    LogService.instance.info('WHEEL', 'spin duration: ${durationMs}ms, targetAngle=$targetAngle');
    _controller.duration = Duration(milliseconds: durationMs);

    _animation = Tween<double>(
      begin: _currentAngle,
      end: targetAngle,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.decelerate,
    ));

    _controller.forward(from: 0.0);
    widget.onSpinTriggered();
  }

  void _handlePointerDown(PointerDownEvent event, double wheelDimension) {
    if (widget.candidates.length < 2 || _controller.isAnimating) return;
    final haloDimension = wheelDimension + 64.0;
    final center = haloDimension / 2;
    final radius = wheelDimension / 2;
    final dx = event.localPosition.dx - center;
    final dy = event.localPosition.dy - center;
    final dist = math.sqrt(dx * dx + dy * dy);
    LogService.instance.info('WHEEL', '_handlePointerDown: local=${event.localPosition}, dist=$dist, radius=$radius');

    if (dist <= radius + 30.0) {
      _isCharging = true;
      _chargeStartTime = DateTime.now().millisecondsSinceEpoch;
      _lastPointerX = event.localPosition.dx;
      _lastPointerY = event.localPosition.dy;
      _lastPointerTime = DateTime.now().millisecondsSinceEpoch;
      _dragVelocity = 0.0;
      _lastHapticChargeMs = 0;
      _chargeController.forward(from: 0.0);
      SoundService.instance.startCharge();
      HapticFeedback.selectionClick();
    }
  }

  void _handlePointerMove(PointerMoveEvent event, double wheelDimension) {
    if (!_isCharging) return;
    final haloDimension = wheelDimension + 64.0;
    final center = haloDimension / 2;
    final radius = wheelDimension / 2;
    final dx = event.localPosition.dx - center;
    final dy = event.localPosition.dy - center;
    final dist = math.sqrt(dx * dx + dy * dy);

    final now = DateTime.now().millisecondsSinceEpoch;
    final dt = now - _lastPointerTime;
    if (dt > 10) {
      final deltaX = event.localPosition.dx - _lastPointerX;
      final deltaY = event.localPosition.dy - _lastPointerY;
      final moveDist = math.sqrt(deltaX * deltaX + deltaY * deltaY);
      _dragVelocity = moveDist / dt * 1000;
      _lastPointerX = event.localPosition.dx;
      _lastPointerY = event.localPosition.dy;
      _lastPointerTime = now;
    }

    // Cancel if dragged outside circle with 60px grace margin
    if (dist > radius + 60.0) {
      LogService.instance.info('WHEEL', 'dragged outside: dist=$dist, radius=$radius');
      _cancelCharge();
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    LogService.instance.info('WHEEL', '_handlePointerUp: isCharging=$_isCharging');
    if (!_isCharging) return;
    final wallElapsedMs = DateTime.now().millisecondsSinceEpoch - _chargeStartTime;
    final wallPower = (wallElapsedMs / 2600.0).clamp(0.0, 1.0);
    final chargePower = math.max(_chargeController.value, wallPower);
    final flingPower = (_dragVelocity / 1500.0).clamp(0.0, 1.0);
    final power = math.max(chargePower, flingPower);
    _isCharging = false;
    SoundService.instance.stopCharge();
    _chargeController.reset();
    spin(power: power);
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    LogService.instance.info('WHEEL', '_handlePointerCancel: isCharging=$_isCharging');
    if (_isCharging) {
      final wallElapsedMs = DateTime.now().millisecondsSinceEpoch - _chargeStartTime;
      final wallPower = (wallElapsedMs / 2600.0).clamp(0.0, 1.0);
      final chargePower = math.max(_chargeController.value, wallPower);
      _isCharging = false;
      SoundService.instance.stopCharge();
      _chargeController.reset();
      spin(power: math.max(0.05, chargePower));
    }
  }

  void _cancelCharge() {
    LogService.instance.info('WHEEL', '_cancelCharge: isCharging=$_isCharging');
    if (!_isCharging) return;
    _isCharging = false;
    SoundService.instance.stopCharge();
    _chargeController.reverse();
  }

  @override
  void dispose() {
    SoundService.instance.stopRolling();
    SoundService.instance.stopCharge();
    _controller.dispose();
    _pointerController.dispose();
    _haloController.dispose();
    _chargeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.candidates.isEmpty) {
      return const SizedBox(
        height: 320,
        child: Center(child: Text('No options available for this mode')),
      );
    }

    if (widget.candidates.length == 1) {
      final single = widget.candidates.first;
      return Container(
        width: 300,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark ? Colors.white24 : AppTheme.border,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '🎯 Only 1 Option Found',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            Text(
              single.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            if (single.subtitle.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                single.subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('View Details'),
              onPressed: () => widget.onWinnerSelected(single),
            ),
          ],
        ),
      );
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final wheelDimension = math.min(screenWidth - 48, 320.0).clamp(260.0, 320.0);
    final haloDimension = wheelDimension + 64.0;
    final optionsList = widget.candidates.map((c) => c.title).join(', ');

    final wallElapsedMs = _isCharging ? (DateTime.now().millisecondsSinceEpoch - _chargeStartTime) : 0;
    final wallPower = _isCharging ? (wallElapsedMs / 2600.0).clamp(0.0, 1.0) : 0.0;
    final charge = math.max(_chargeController.value, wallPower);
    final scale = 1.0 + 0.08 * charge;
    final shakeOffset = Offset(
      math.sin(charge * 65.0) * 3.5 * charge,
      math.cos(charge * 65.0) * 3.5 * charge,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) => _handlePointerDown(event, wheelDimension),
          onPointerMove: (event) => _handlePointerMove(event, wheelDimension),
          onPointerUp: _handlePointerUp,
          onPointerCancel: _handlePointerCancel,
          child: Transform.translate(
            offset: shakeOffset,
            child: Transform.scale(
              scale: scale,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // Smooth circular ambient and dynamic charging power halo behind wheel
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _chargeController,
                      builder: (context, _) => CustomPaint(
                        size: Size(haloDimension, haloDimension),
                        painter: _WheelHaloPainter(
                          wheelRadius: wheelDimension / 2,
                          chargeProgress: charge,
                          isDark: Theme.of(context).brightness == Brightness.dark,
                        ),
                      ),
                    ),
                  ),
                  // RepaintBoundary isolates wheel rotation animation at 60/120fps
                  Semantics(
                    label: 'Spinning wheel with candidates: $optionsList',
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_haloController, _chargeController]),
                        builder: (context, _) => CustomPaint(
                          size: Size(wheelDimension, wheelDimension),
                          painter: _WheelPainter(
                            candidates: widget.candidates,
                            rotationAngle: _currentAngle,
                            isDark: Theme.of(context).brightness == Brightness.dark,
                            winningSliceIndex: _winningSliceIndex,
                            haloPulseProgress: _haloController.value,
                            spinVelocity: _controller.isAnimating ? (1.0 - _controller.value) : 0.0,
                            chargeProgress: _chargeController.value,
                          ),
                        ),
                      ),
                    ),
                  ),
            // Sleek golden-capped top pointer indicator with physical spring flapper
            Positioned(
              top: 18,
              child: AnimatedBuilder(
                animation: _pointerController,
                builder: (context, child) {
                  final flap = math.sin(_pointerController.value * math.pi) * -0.16;
                  return Transform.rotate(
                    angle: flap,
                    alignment: Alignment.topCenter,
                    child: child,
                  );
                },
                child: CustomPaint(
                  size: const Size(36, 44),
                  painter: _PointerPainter(),
                ),
              ),
            ),
            // Layered tactile center spin button
            Semantics(
              button: true,
              enabled: widget.candidates.length >= 2 && !_controller.isAnimating,
              label: 'Spin the wheel',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: spin,
                child: Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      colors: [
                        Color(0xFFEF4444), // Bright Flame
                        Color(0xFFB91C1C), // Deep Crimson
                      ],
                      center: Alignment(-0.2, -0.3),
                      radius: 0.9,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFDC2626).withAlpha(120),
                        blurRadius: 18,
                        spreadRadius: 2,
                        offset: const Offset(0, 6),
                      ),
                      const BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                    border: Border.all(color: Colors.white, width: 4.5),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isCharging) ...[
                          Text(
                            '${(math.max(_chargeController.value, (DateTime.now().millisecondsSinceEpoch - _chargeStartTime) / 2600.0).clamp(0.0, 1.0) * 100).toInt()}%',
                            style: const TextStyle(
                              color: Color(0xFFFEF08A),
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            _chargeController.value >= 0.98 ? 'MAX!' : 'POWER',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.bold,
                              fontSize: 9,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ] else ...[
                          const Icon(
                            Icons.play_arrow_rounded,
                            color: Color(0xFFFEF08A), // Soft gold accent
                            size: 16,
                          ),
                          Transform.translate(
                            offset: const Offset(0, -2),
                            child: const Text(
                              'SPIN!',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                letterSpacing: 1.2,
                                shadows: [
                                  Shadow(
                                    color: Color(0x66000000),
                                    blurRadius: 3,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
  const SizedBox(height: 12),
  Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.white.withAlpha(12)
          : Colors.black.withAlpha(8),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      'Hold wheel to charge spin',
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white60
            : AppTheme.textMuted,
      ),
    ),
  ),
  if (widget.latitude != null && widget.longitude != null) ...[
    const SizedBox(height: 6),
    Semantics(
      button: true,
      label: 'Current location: ${_formatLocationDisplay(locationName: widget.locationName)}. Tap to refresh GPS.',
      child: Tooltip(
        message: 'Tap to refresh GPS location',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('spinning_wheel_location_chip'),
            onTap: widget.onLocationTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.primary.withAlpha(Theme.of(context).brightness == Brightness.dark ? 26 : 14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.primary.withAlpha(Theme.of(context).brightness == Brightness.dark ? 70 : 45),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    size: 13,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatLocationDisplay(locationName: widget.locationName),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFFFCA5A5)
                          : AppTheme.primary,
                      letterSpacing: 0.1,
                    ),
                  ),
                  if (widget.onLocationTap != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.sync_rounded,
                      size: 12,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFFFCA5A5).withAlpha(180)
                          : AppTheme.primary.withAlpha(180),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  ],
],
);
  }

  String _formatLocationDisplay({String? locationName}) {
    if (locationName != null && locationName.trim().isNotEmpty) {
      return locationName.trim();
    }
    return 'Locating...';
  }
}

class _WheelPainter extends CustomPainter {
  final List<WheelCandidate> candidates;
  final double rotationAngle;
  final bool isDark;
  final int? winningSliceIndex;
  final double haloPulseProgress;
  final double spinVelocity;
  final double chargeProgress;

  // Harmonious, appetizing culinary palette
  static const List<Color> _palette = [
    Color(0xFFE11D48), // Cranberry Red
    Color(0xFFF97316), // Warm Tangerine
    Color(0xFF0D9488), // Mediterranean Teal
    Color(0xFFD97706), // Toasted Amber
    Color(0xFF7C3AED), // Royal Plum
    Color(0xFF16A34A), // Fresh Basil
    Color(0xFFEA580C), // Roasted Paprika
    Color(0xFF0284C7), // Pacific Ocean
    Color(0xFFBE123C), // Deep Bordeaux
    Color(0xFFCA8A04), // Saffron Gold
  ];

  _WheelPainter({
    required this.candidates,
    required this.rotationAngle,
    required this.isDark,
    this.winningSliceIndex,
    this.haloPulseProgress = 0.0,
    this.spinVelocity = 0.0,
    this.chargeProgress = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final sliceCount = candidates.length;
    final sliceAngle = (2 * math.pi) / sliceCount;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotationAngle);
    canvas.translate(-center.dx, -center.dy);

    final paint = Paint()..style = PaintingStyle.fill;
    final strokeWidth = sliceCount > 50 ? 0.4 : (sliceCount > 24 ? 0.9 : 2.0);
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withAlpha(sliceCount > 60 ? 140 : 220)
      ..strokeWidth = strokeWidth;

    // Draw Slices
    for (int i = 0; i < sliceCount; i++) {
      paint.color = _palette[i % _palette.length];
      final startAngle = i * sliceAngle;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 6),
        startAngle,
        sliceAngle,
        true,
        paint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 6),
        startAngle,
        sliceAngle,
        true,
        borderPaint,
      );

      // Draw slice label with orientation flip on left hemisphere (never upside-down!)
      canvas.save();
      final textAngle = startAngle + (sliceAngle / 2);
      final normAngle = textAngle % (2 * math.pi);
      final isLeftHemisphere = normAngle > math.pi / 2 && normAngle < math.pi * 3 / 2;

      canvas.translate(center.dx, center.dy);
      canvas.rotate(textAngle);

      final title = candidates[i].title;
      final double fontSize;
      final int maxChars;
      if (sliceCount > 60) {
        fontSize = 5.5;
        maxChars = 6;
      } else if (sliceCount > 35) {
        fontSize = 7.5;
        maxChars = 8;
      } else if (sliceCount > 18) {
        fontSize = 9.0;
        maxChars = 10;
      } else if (sliceCount > 12) {
        fontSize = 9.5;
        maxChars = 10;
      } else if (sliceCount > 8) {
        fontSize = 11.0;
        maxChars = 12;
      } else {
        fontSize = 12.5;
        maxChars = 15;
      }

      final runes = title.runes.toList();
      final label = runes.length > maxChars ? '${String.fromCharCodes(runes.take(maxChars - 1))}…' : title;

      final textSpan = TextSpan(
        text: label,
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: sliceCount > 40 ? -0.2 : 0.2,
          shadows: const [
            Shadow(color: Color(0x99000000), blurRadius: 4, offset: Offset(0, 1.5)),
            Shadow(color: Color(0x44000000), blurRadius: 8, offset: Offset(0, 2)),
          ],
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

      if (isLeftHemisphere) {
        // Flip 180° so text is always right-side-up, reading from outer edge towards center
        canvas.rotate(math.pi);
        final xOffset = -(radius - (sliceCount > 50 ? 18 : 28));
        textPainter.paint(
          canvas,
          Offset(xOffset, -textPainter.height / 2),
        );
      } else {
        // Right hemisphere: reads from center towards outer rim
        final xOffset = radius * (sliceCount > 50 ? 0.30 : 0.38);
        textPainter.paint(
          canvas,
          Offset(xOffset, -textPainter.height / 2),
        );
      }

      canvas.restore();
    }

    // Outer wheel bevel rim (Cream/Metallic ring)
    final outerRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = isDark ? const Color(0xFF382A2A) : const Color(0xFFFFF7ED)
      ..strokeWidth = 9.0;
    canvas.drawCircle(center, radius - 4.5, outerRimPaint);

    final outerGoldBorder = Paint()
      ..style = PaintingStyle.stroke
      ..color = Color.lerp(
        const Color(0xFFD97706),
        const Color(0xFFF59E0B),
        chargeProgress,
      )!
      ..strokeWidth = 2.0;
    canvas.drawCircle(center, radius - 1, outerGoldBorder);

    final innerGoldBorder = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFFBBF24).withAlpha(180)
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius - 9, innerGoldBorder);

    // Decorative golden pegs at each slice boundary
    final pegPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFF59E0B);
    final pegHighlight = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white.withAlpha((220 + (35 * chargeProgress)).clamp(0, 255).toInt());

    final pegStep = sliceCount > 50 ? 4 : (sliceCount > 24 ? 2 : 1);
    final pegRadius = sliceCount > 40 ? 1.8 : (sliceCount > 20 ? 2.4 : 3.2);

    for (int i = 0; i < sliceCount; i += pegStep) {
      final pegAngle = i * sliceAngle;
      final pegX = center.dx + (radius - 5) * math.cos(pegAngle);
      final pegY = center.dy + (radius - 5) * math.sin(pegAngle);

      canvas.drawCircle(Offset(pegX, pegY), pegRadius, pegPaint);
      canvas.drawCircle(Offset(pegX - 0.6, pegY - 0.6), pegRadius * 0.35, pegHighlight);
    }

    // Highlight winning slice with radiant golden halo when settled
    if (winningSliceIndex != null && winningSliceIndex! < sliceCount) {
      final startAngle = winningSliceIndex! * sliceAngle;
      final haloPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0 + 3.0 * haloPulseProgress
        ..color = const Color(0xFFFBBF24).withAlpha((160 + (80 * haloPulseProgress).toInt()).clamp(0, 255));

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 6),
        startAngle,
        sliceAngle,
        true,
        haloPaint,
      );
    }

    canvas.restore();

    // Speed line motion streaks during peak spin velocity
    if (spinVelocity > 0.3) {
      final streakAlpha = ((spinVelocity - 0.3) / 0.7 * 130).clamp(0, 130).toInt();
      final streakPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = Colors.white.withAlpha(streakAlpha);
      canvas.drawCircle(center, radius - 7, streakPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) {
    return oldDelegate.rotationAngle != rotationAngle ||
        oldDelegate.candidates != candidates ||
        oldDelegate.isDark != isDark ||
        oldDelegate.winningSliceIndex != winningSliceIndex ||
        oldDelegate.haloPulseProgress != haloPulseProgress ||
        oldDelegate.spinVelocity != spinVelocity ||
        oldDelegate.chargeProgress != chargeProgress;
  }
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final centerTop = Offset(size.width / 2, 8);

    // Pointer needle path (sleek teardrop / faceted arrowhead pointing down)
    final path = Path()
      ..moveTo(size.width / 2, size.height) // Sharp bottom tip pointing to winning wedge
      ..lineTo(4, 14) // Left shoulder
      ..quadraticBezierTo(2, 4, size.width / 2, 4) // Rounded top arc
      ..quadraticBezierTo(size.width - 2, 4, size.width - 4, 14) // Right shoulder
      ..close();

    // Soft drop shadow
    canvas.drawShadow(path, Colors.black.withAlpha(180), 6.0, true);

    // Body fill (Flame Red gradient)
    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    // Golden metallic border
    final borderPaint = Paint()
      ..color = const Color(0xFFFBBF24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    canvas.drawPath(path, borderPaint);

    // Center pivot rivet / gold cap at top
    final rivetPaint = Paint()
      ..color = const Color(0xFFD97706)
      ..style = PaintingStyle.fill;
    final rivetGleam = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawCircle(centerTop, 4.5, rivetPaint);
    canvas.drawCircle(Offset(centerTop.dx - 1.2, centerTop.dy - 1.2), 1.5, rivetGleam);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _WheelHaloPainter extends CustomPainter {
  final double wheelRadius;
  final double chargeProgress;
  final bool isDark;

  _WheelHaloPainter({
    required this.wheelRadius,
    required this.chargeProgress,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 1. Subtle base ambient radial glow behind wheel (always present)
    final baseRadius = wheelRadius + 14.0;
    final basePaint = Paint()
      ..shader = RadialGradient(
        colors: [
          (chargeProgress > 0.01 ? const Color(0xFF0284C7) : AppTheme.primary)
              .withAlpha(isDark ? 30 : 20),
          (chargeProgress > 0.01 ? const Color(0xFF0284C7) : AppTheme.primary)
              .withAlpha(0),
        ],
        stops: const [0.75, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: baseRadius));
    canvas.drawCircle(center, baseRadius, basePaint);

    // 2. High-energy multi-layer electric plasma aura during hold-to-charge
    if (chargeProgress > 0.01) {
      // Scales smoothly outwards as power charges: extends up to wheelRadius + 30px at 100%
      final auraRadius = wheelRadius + 12.0 + (chargeProgress * 18.0);

      // Layered electric cyan -> azure plasma -> royal cobalt -> deep sapphire
      // Outer stop is 100% transparent, completely eliminating rectangular edge clipping
      final plasmaPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF67E8F9).withAlpha((chargeProgress * 215).clamp(0, 240).toInt()), // Electric Cyan
            const Color(0xFF0284C7).withAlpha((chargeProgress * 185).clamp(0, 210).toInt()), // Azure Plasma
            const Color(0xFF2563EB).withAlpha((chargeProgress * 130).clamp(0, 155).toInt()), // Royal Cobalt
            const Color(0xFF1D4ED8).withAlpha((chargeProgress * 70).clamp(0, 90).toInt()),   // Deep Sapphire
            const Color(0x001D4ED8), // 100% Transparent border
          ],
          stops: const [
            0.0,
            0.45,
            0.72,
            0.88,
            1.0,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: auraRadius));

      canvas.drawCircle(center, auraRadius, plasmaPaint);

      // Luminous high-frequency energy rim hugging the outer boundary of the wheel
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 + (chargeProgress * 2.5)
        ..color = Color.lerp(
          const Color(0xFF0284C7),
          const Color(0xFF67E8F9),
          chargeProgress,
        )!.withAlpha((chargeProgress * 220).clamp(0, 250).toInt());
      canvas.drawCircle(center, wheelRadius, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WheelHaloPainter oldDelegate) {
    return oldDelegate.wheelRadius != wheelRadius ||
        oldDelegate.chargeProgress != chargeProgress ||
        oldDelegate.isDark != isDark;
  }
}
