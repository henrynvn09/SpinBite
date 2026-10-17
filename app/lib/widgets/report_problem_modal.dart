import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:app/services/log_service.dart';
import 'package:app/theme/app_theme.dart';

class ReportProblemModal extends StatefulWidget {
  final LogService? logService;
  final VoidCallback? onSubmitted;

  const ReportProblemModal({
    super.key,
    this.logService,
    this.onSubmitted,
  });

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.5,
        ),
        child: const ReportProblemModal(),
      ),
    );
  }

  @override
  State<ReportProblemModal> createState() => _ReportProblemModalState();
}

class _ReportProblemModalState extends State<ReportProblemModal> {
  late final LogService _logService;
  late bool _isShakeEnabled;
  late final TapGestureRecognizer _learnMoreRecognizer;

  @override
  void initState() {
    super.initState();
    _logService = widget.logService ?? LogService.instance;
    _isShakeEnabled = _logService.isShakeToReportEnabled;
    _learnMoreRecognizer = TapGestureRecognizer()..onTap = _onLearnMore;
  }

  @override
  void dispose() {
    _learnMoreRecognizer.dispose();
    super.dispose();
  }

  void _onToggleShake(bool value) {
    setState(() {
      _isShakeEnabled = value;
    });
    _logService.setShakeToReportEnabled(value);
  }

  void _onContinue() async {
    final result = await _logService.sendLogs();
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onSubmitted?.call();

    final count = result['entriesCount'] ?? 0;
    final reportId = result['reportId'];
    final msg = reportId != null
        ? 'Diagnostic logs ($count entries) uploaded. Report ID: $reportId'
        : 'Diagnostic logs ($count entries) collected. Thank you!';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _onLearnMore() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Diagnostic logs include recent network, state, and UI events to diagnose issues.'),
        duration: Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppTheme.darkSurface : Colors.white;
    final textColor = isDark ? AppTheme.darkTextPrimary : const Color(0xFF1E293B);
    final mutedColor = isDark ? Colors.white70 : const Color(0xFF64748B);
    final closeBg = isDark ? Colors.white12 : const Color(0xFFF1F5F9);
    final closeIconColor = isDark ? Colors.white70 : const Color(0xFF334155);
    final handleColor = isDark ? Colors.white24 : Colors.grey.shade300;
    const accentBlue = Color(0xFF0084FF);

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top Bar with Drag Handle and Close Button
            SizedBox(
              height: 40,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: handleColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Positioned(
                    right: 14,
                    top: 6,
                    child: Semantics(
                      label: 'Close report dialog',
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: closeBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.close, size: 16, color: closeIconColor),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Centered Device Shake Illustration
                    const ShakeDeviceIllustration(),
                    const SizedBox(height: 8),
                    // Title
                    Text(
                      'Report a technical problem',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Description with Learn More
                    Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: mutedColor,
                        ),
                        children: [
                          const TextSpan(
                            text: 'If a feature or product isn\'t working correctly, you can give feedback to help us make SpinBite better. Diagnostic logs will be included automatically. ',
                          ),
                          TextSpan(
                            text: 'Learn more',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: accentBlue,
                            ),
                            recognizer: _learnMoreRecognizer,
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    // Shake Device Toggle Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Shake device to report a problem',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: textColor,
                          ),
                        ),
                        Switch(
                          value: _isShakeEnabled,
                          activeThumbColor: Colors.white,
                          activeTrackColor: accentBlue,
                          onChanged: _onToggleShake,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Continue Button
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accentBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                        ),
                        onPressed: _onContinue,
                        child: const Text(
                          'Continue',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ShakeDeviceIllustration extends StatelessWidget {
  const ShakeDeviceIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: 80,
      height: 52,
      child: CustomPaint(
        painter: _ShakeIllustrationPainter(isDark: isDark),
      ),
    );
  }
}

class _ShakeIllustrationPainter extends CustomPainter {
  final bool isDark;

  _ShakeIllustrationPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final waveColor = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    final wavePaint = Paint()
      ..color = waveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    // Draw vibration waves on top-right
    final trCenter = Offset(center.dx + 16, center.dy - 8);
    canvas.drawArc(
      Rect.fromCircle(center: trCenter, radius: 11),
      -pi / 4,
      pi / 2.5,
      false,
      wavePaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: trCenter, radius: 16),
      -pi / 4,
      pi / 2.5,
      false,
      wavePaint,
    );

    // Draw vibration waves on bottom-left
    final blCenter = Offset(center.dx - 16, center.dy + 8);
    canvas.drawArc(
      Rect.fromCircle(center: blCenter, radius: 11),
      3 * pi / 4,
      pi / 2.5,
      false,
      wavePaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: blCenter, radius: 16),
      3 * pi / 4,
      pi / 2.5,
      false,
      wavePaint,
    );

    // Draw tilted smartphone
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-14 * pi / 180);

    const phoneWidth = 28.0;
    const phoneHeight = 44.0;
    final phoneRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: phoneWidth, height: phoneHeight),
      const Radius.circular(6),
    );

    // Subtle drop shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawRRect(phoneRect.shift(const Offset(0, 2)), shadowPaint);

    // Phone body fill
    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFE2E8F0),
        ],
      ).createShader(phoneRect.outerRect);
    canvas.drawRRect(phoneRect, bodyPaint);

    // Phone outline border
    final borderPaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(phoneRect, borderPaint);

    // Screen shapes inside phone
    // White rounded card near top
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, -7), width: 14, height: 12),
      const Radius.circular(3),
    );
    canvas.drawRRect(cardRect, Paint()..color = Colors.white.withValues(alpha: 0.9));

    // Blue sphere at bottom left
    const blueColor = Color(0xFF0084FF);
    canvas.drawCircle(
      const Offset(-5, 9),
      4.2,
      Paint()..color = blueColor,
    );

    // Triangle shape at bottom right
    final triPath = Path()
      ..moveTo(2, 4)
      ..lineTo(9, 9)
      ..lineTo(2, 14)
      ..close();
    canvas.drawPath(triPath, Paint()..color = Colors.white.withValues(alpha: 0.85));

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShakeIllustrationPainter oldDelegate) {
    return oldDelegate.isDark != isDark;
  }
}
