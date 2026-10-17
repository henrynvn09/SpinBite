import 'package:flutter/material.dart';
import 'package:app/config/feature_flags.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/theme/app_theme.dart';

class ModeSelector extends StatelessWidget {
  final SpinMode activeMode;
  final ValueChanged<SpinMode> onModeChanged;
  final EdgeInsetsGeometry margin;

  const ModeSelector({
    super.key,
    required this.activeMode,
    required this.onModeChanged,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final modes = [
      if (FeatureFlags.cuisineMode != CuisineMode.disabled) SpinMode.cuisine,
      SpinMode.dish,
      SpinMode.restaurant,
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: Container(
        margin: margin,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF261C1C) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDark ? Colors.white12 : const Color(0xFFF0E4DC),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(isDark ? 40 : 10),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < modes.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                _buildModePill(
                  context: context,
                  mode: modes[i],
                  isActive: activeMode == modes[i],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModePill({
    required BuildContext context,
    required SpinMode mode,
    required bool isActive,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pillText = isActive
        ? Colors.white
        : (isDark ? AppTheme.darkTextPrimary.withAlpha(200) : AppTheme.textPrimary.withAlpha(220));

    return Semantics(
      button: true,
      selected: isActive,
      label: '${mode.label} mode',
      child: GestureDetector(
        onTap: () => onModeChanged(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            gradient: isActive
                ? const LinearGradient(
                    colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isActive ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: const Color(0xFFDC2626).withAlpha(70),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            mode.label,
            style: TextStyle(
              color: pillText,
              fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
              fontSize: 12.0,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ),
    );
  }
}
