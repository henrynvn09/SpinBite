import 'package:flutter/material.dart';
import 'package:app/theme/app_theme.dart';

class DishPoolSlider extends StatefulWidget {
  final int currentCount;
  final ValueChanged<int> onCountChanged;

  const DishPoolSlider({
    super.key,
    required this.currentCount,
    required this.onCountChanged,
  });

  @override
  State<DishPoolSlider> createState() => _DishPoolSliderState();
}

class _DishPoolSliderState extends State<DishPoolSlider> {
  late double _dragValue;

  @override
  void initState() {
    super.initState();
    _dragValue = widget.currentCount.toDouble();
  }

  @override
  void didUpdateWidget(covariant DishPoolSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentCount != widget.currentCount) {
      _dragValue = widget.currentCount.toDouble();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayInt = _dragValue.round();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
              const Icon(Icons.tune_rounded, size: 16, color: AppTheme.primary),
              const SizedBox(width: 5),
              Text(
                'Dishes:',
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
                  '$displayInt',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const Spacer(),
              _buildPresetPill(8),
              const SizedBox(width: 4),
              _buildPresetPill(20),
              const SizedBox(width: 4),
              _buildPresetPill(50),
              const SizedBox(width: 4),
              _buildPresetPill(100),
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
              label: 'Number of dishes to randomize on wheel',
              value: '$displayInt dishes',
              child: Slider(
                value: _dragValue.clamp(2.0, 100.0),
                min: 2.0,
                max: 100.0,
                divisions: 98,
                onChanged: (val) {
                  setState(() {
                    _dragValue = val;
                  });
                },
                onChangeEnd: (val) {
                  widget.onCountChanged(val.round());
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetPill(int count) {
    final isSelected = widget.currentCount == count;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Set pool size to $count dishes',
      child: GestureDetector(
        onTap: () {
          setState(() {
            _dragValue = count.toDouble();
          });
          widget.onCountChanged(count);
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
            '$count',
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
