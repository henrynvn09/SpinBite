import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:app/services/location_service.dart';
import 'package:app/theme/app_theme.dart';

class LocationGate extends StatelessWidget {
  final LocationFailureReason? failureReason;
  final bool isRequesting;
  final VoidCallback onRequestLocation;

  const LocationGate({
    super.key,
    required this.failureReason,
    required this.isRequesting,
    required this.onRequestLocation,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Pulsing radar visual
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.primary.withAlpha(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primary.withAlpha(isDark ? 40 : 25),
                            blurRadius: 36,
                            spreadRadius: 8,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.primary.withAlpha(40),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.near_me_rounded,
                              size: 38,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Headline
                    Text(
                      'Location Access Required',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        color: isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'SpinBite discovers authentic dishes and restaurants near your precise GPS position within your chosen radius. We never use arbitrary fallback locations.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: isDark ? AppTheme.darkTextPrimary.withAlpha(180) : AppTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Platform-specific recovery instruction banner
                    if (failureReason == LocationFailureReason.permissionDeniedForever)
                      _buildPermanentlyDeniedNotice(context, isDark)
                    else if (failureReason == LocationFailureReason.serviceDisabled)
                      _buildServiceDisabledNotice(context, isDark)
                    else if (failureReason == LocationFailureReason.timeoutOrError)
                      _buildErrorNotice(context, isDark),

                    const SizedBox(height: 24),

                    // Primary Action Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: isRequesting ? null : _handlePrimaryAction,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: isRequesting
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(_getActionButtonIcon(), size: 20),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _getActionButtonLabel(),
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  }

  Widget _buildPermanentlyDeniedNotice(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2E1F1F) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.red.shade900 : const Color(0xFFFECDD3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lock_outline_rounded, size: 18, color: Colors.red.shade700),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Location Permission Blocked',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.red.shade700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            kIsWeb
                ? 'Location is blocked in your browser. Click the site settings icon in your browser address bar, set Location to "Allow", and tap Check Again.'
                : 'Location is permanently denied. Tap below to open App Settings and grant location access to SpinBite.',
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: isDark ? AppTheme.darkTextPrimary.withAlpha(200) : const Color(0xFF881337),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServiceDisabledNotice(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2E2215) : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.amber.shade900 : const Color(0xFFFDE68A),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.location_off_rounded, size: 18, color: Colors.amber.shade800),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Device GPS is turned off. Please enable Location in your device quick settings, then tap Retry.',
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: isDark ? Colors.amber.shade200 : const Color(0xFF78350F),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorNotice(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF221E1E) : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: AppTheme.textMuted),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'GPS lookup timed out. Please verify your connection and tap Retry.',
              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  void _handlePrimaryAction() {
    if (!kIsWeb && failureReason == LocationFailureReason.permissionDeniedForever) {
      LocationService.openAppSettings();
      return;
    }
    if (!kIsWeb && failureReason == LocationFailureReason.serviceDisabled) {
      LocationService.openLocationSettings();
      return;
    }
    onRequestLocation();
  }

  IconData _getActionButtonIcon() {
    if (!kIsWeb && failureReason == LocationFailureReason.permissionDeniedForever) {
      return Icons.settings_rounded;
    }
    if (!kIsWeb && failureReason == LocationFailureReason.serviceDisabled) {
      return Icons.my_location_rounded;
    }
    return Icons.near_me_rounded;
  }

  String _getActionButtonLabel() {
    if (!kIsWeb && failureReason == LocationFailureReason.permissionDeniedForever) {
      return 'Open App Settings';
    }
    if (failureReason == LocationFailureReason.permissionDeniedForever) {
      return 'Check Again';
    }
    if (failureReason == LocationFailureReason.serviceDisabled ||
        failureReason == LocationFailureReason.timeoutOrError) {
      return 'Retry Location';
    }
    return 'Allow Location Access';
  }
}
