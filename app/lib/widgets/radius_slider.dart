import 'package:flutter/material.dart';
import 'package:app/theme/app_theme.dart';

class RadiusSlider extends StatefulWidget {
  final double currentMiles;
  final ValueChanged<double> onRadiusChanged;

  const RadiusSlider({
    super.key,
    required this.currentMiles,
    required this.onRadiusChanged,
  });

  @override
  State<RadiusSlider> createState() => _RadiusSliderState();
}

class _RadiusSliderState extends State<RadiusSlider> {
  late double _dragValue;

  @override
  void initState() {
    super.initState();
    _dragValue = widget.currentMiles;
  }

  @override
  void didUpdateWidget(covariant RadiusSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.currentMiles - widget.currentMiles).abs() > 0.05) {
      _dragValue = widget.currentMiles;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayInt = _dragValue.round();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF261C1C) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFFECACA),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 30 : 8),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.near_me_rounded, size: 16, color: AppTheme.primary),
              const SizedBox(width: 5),
              Text(
                'Radius:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppTheme.darkTextPrimary.withAlpha(220) : AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$displayInt mi',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const Spacer(),
              _buildPresetPill(5),
              const SizedBox(width: 4),
              _buildPresetPill(10),
              const SizedBox(width: 4),
              _buildPresetPill(15),
              const SizedBox(width: 4),
              _buildPresetPill(25),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppTheme.primary,
              inactiveTrackColor: AppTheme.primary.withAlpha(40),
              thumbColor: AppTheme.primary,
              overlayColor: AppTheme.primary.withAlpha(30),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              trackHeight: 3.5,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Semantics(
              slider: true,
              label: 'Search radius in miles',
              value: '$displayInt miles',
              child: Slider(
                value: _dragValue.clamp(1.0, 40.0),
                min: 1.0,
                max: 40.0,
                divisions: 39,
                onChanged: (val) {
                  setState(() {
                    _dragValue = val;
                  });
                },
                onChangeEnd: (val) {
                  widget.onRadiusChanged(val);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetPill(int miles) {
    final isSelected = (widget.currentMiles.round() == miles);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Set search radius to $miles miles',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            _dragValue = miles.toDouble();
          });
          widget.onRadiusChanged(miles.toDouble());
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.primary
                : (isDark ? Colors.white10 : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? AppTheme.primary
                  : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
              width: 0.8,
            ),
          ),
          child: Text(
            '$miles',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : (isDark ? AppTheme.darkTextPrimary : AppTheme.textMuted),
            ),
          ),
        ),
      ),
    );
  }
}
