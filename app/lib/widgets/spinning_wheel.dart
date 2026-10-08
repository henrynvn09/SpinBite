import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/theme/app_theme.dart';

class SpinningWheelWidget extends StatefulWidget {
  final List<WheelCandidate> candidates;
  final bool isSpinning;
  final VoidCallback onSpinTriggered;
  final ValueChanged<WheelCandidate> onWinnerSelected;

  const SpinningWheelWidget({
    super.key,
    required this.candidates,
    required this.isSpinning,
    required this.onSpinTriggered,
    required this.onWinnerSelected,
  });

  @override
  State<SpinningWheelWidget> createState() => _SpinningWheelWidgetState();
}

class _SpinningWheelWidgetState extends State<SpinningWheelWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  double _currentAngle = 0;
  int _lastTickSlice = -1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3800),
    );

    _controller.addListener(() {
      setState(() {
        _currentAngle = _animation.value;
      });
      _checkHapticTick();
    });

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        HapticFeedback.mediumImpact();
        _determineWinner();
      }
    });
  }

  void _checkHapticTick() {
    if (widget.candidates.isEmpty) return;
    final sliceAngle = (2 * math.pi) / widget.candidates.length;
    final currentSlice = (_currentAngle / sliceAngle).floor();
    if (currentSlice != _lastTickSlice) {
      _lastTickSlice = currentSlice;
      HapticFeedback.selectionClick();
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
    widget.onWinnerSelected(widget.candidates[winnerIndex]);
  }

  void spin() {
    if (widget.candidates.isEmpty || _controller.isAnimating) return;

    final random = math.Random();
    // 5 to 8 full revolutions + random slice offset
    final extraSpins = (5 + random.nextInt(4)) * 2 * math.pi;
    final targetOffset = random.nextDouble() * 2 * math.pi;
    final targetAngle = _currentAngle + extraSpins + targetOffset;

    _animation = Tween<double>(
      begin: _currentAngle,
      end: targetAngle,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

    _controller.forward(from: 0.0);
    widget.onSpinTriggered();
  }

  @override
  void dispose() {
    _controller.dispose();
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            // RepaintBoundary isolates wheel rotation animation at 60/120fps
            RepaintBoundary(
              child: CustomPaint(
                size: const Size(320, 320),
                painter: _WheelPainter(
                  candidates: widget.candidates,
                  rotationAngle: _currentAngle,
                ),
              ),
            ),
            // Top pointer indicator
            Positioned(
              top: 0,
              child: CustomPaint(
                size: const Size(28, 36),
                painter: _PointerPainter(),
              ),
            ),
            // Center spin button
            GestureDetector(
              onTap: spin,
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withAlpha(100),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(color: Colors.white, width: 4),
                ),
                child: const Center(
                  child: Text(
                    'SPIN!',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WheelPainter extends CustomPainter {
  final List<WheelCandidate> candidates;
  final double rotationAngle;

  static const List<Color> _palette = [
    Color(0xFFDC2626), // Primary Flame Red
    Color(0xFFF87171), // Warm Coral
    Color(0xFFEA580C), // Orange
    Color(0xFFF59E0B), // Amber Gold
    Color(0xFF10B981), // Emerald
    Color(0xFF06B6D4), // Cyan
    Color(0xFF6366F1), // Indigo
    Color(0xFF8B5CF6), // Purple
    Color(0xFFEC4899), // Pink
    Color(0xFFD97706), // Warm Bronze
  ];

  _WheelPainter({
    required this.candidates,
    required this.rotationAngle,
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
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white
      ..strokeWidth = 2.5;

    for (int i = 0; i < sliceCount; i++) {
      paint.color = _palette[i % _palette.length];
      final startAngle = i * sliceAngle;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sliceAngle,
        true,
        paint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sliceAngle,
        true,
        borderPaint,
      );

      // Draw slice label
      canvas.save();
      final textAngle = startAngle + (sliceAngle / 2);
      canvas.translate(center.dx, center.dy);
      canvas.rotate(textAngle);

      final title = candidates[i].title;
      final textSpan = TextSpan(
        text: title.length > 14 ? '${title.substring(0, 12)}…' : title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          shadows: [
            Shadow(color: Colors.black38, blurRadius: 2, offset: Offset(1, 1)),
          ],
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

      textPainter.paint(
        canvas,
        Offset(radius * 0.40, -textPainter.height / 2),
      );

      canvas.restore();
    }

    // Outer wheel border
    final outerRing = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white
      ..strokeWidth = 5;
    canvas.drawCircle(center, radius, outerRing);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) {
    return oldDelegate.rotationAngle != rotationAngle ||
        oldDelegate.candidates != candidates;
  }
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, size.height) // bottom tip
      ..lineTo(0, 0) // top left
      ..lineTo(size.width, 0) // top right
      ..close();

    final paint = Paint()
      ..color = AppTheme.textPrimary
      ..style = PaintingStyle.fill;

    final border = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawPath(path, paint);
    canvas.drawPath(path, border);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
