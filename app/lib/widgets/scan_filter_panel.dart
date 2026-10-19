import 'package:flutter/material.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/theme/app_theme.dart';
import 'package:app/widgets/cuisine_selection_sheet.dart';

class ScanFilterPanel extends StatefulWidget {
  final double radiusMiles;
  final ValueChanged<double> onRadiusChanged;
  final SpinMode spinMode;
  final int dishPoolSize;
  final ValueChanged<int> onDishPoolChanged;
  final List<String> cuisines;
  final String? selectedCuisine;
  final ValueChanged<String?> onCuisineSelected;
  final Set<String>? selectedCuisines;
  final ValueChanged<Set<String>>? onCuisinesChanged;
  final bool isGoogleMode;
  final double minRating;
  final ValueChanged<double>? onMinRatingChanged;
  final int minReviewCount;
  final ValueChanged<int>? onMinReviewCountChanged;
  final int restaurantPoolSize;
  final ValueChanged<int>? onRestaurantPoolSizeChanged;
  final VoidCallback? onRefreshLocation;

  const ScanFilterPanel({
    super.key,
    required this.radiusMiles,
    required this.onRadiusChanged,
    required this.spinMode,
    required this.dishPoolSize,
    required this.onDishPoolChanged,
    required this.cuisines,
    required this.selectedCuisine,
    required this.onCuisineSelected,
    this.selectedCuisines,
    this.onCuisinesChanged,
    this.isGoogleMode = false,
    this.minRating = 0.0,
    this.onMinRatingChanged,
    this.minReviewCount = 0,
    this.onMinReviewCountChanged,
    this.restaurantPoolSize = 8,
    this.onRestaurantPoolSizeChanged,
    this.onRefreshLocation,
  });

  @override
  State<ScanFilterPanel> createState() => _ScanFilterPanelState();
}

class _ScanFilterPanelState extends State<ScanFilterPanel> {
  late double _radiusDragValue;
  late double _poolDragValue;
  late double _restaurantPoolDragValue;
  late double _ratingDragValue;
  late double _reviewDragValue;

  static const List<double> _radiusPresets = [5.0, 10.0, 15.0, 25.0];
  static const List<int> _poolPresets = [8, 20, 50, 100];
  static const List<int> _restaurantPoolPresets = [4, 8, 12, 20];
  static const List<double> _ratingPresets = [0.0, 3.5, 4.0, 4.5];
  static const List<int> _reviewPresets = [0, 50, 100, 250];

  @override
  void initState() {
    super.initState();
    _radiusDragValue = widget.radiusMiles;
    _poolDragValue = widget.dishPoolSize.toDouble();
    _restaurantPoolDragValue = widget.restaurantPoolSize.toDouble();
    _ratingDragValue = widget.minRating;
    _reviewDragValue = widget.minReviewCount.toDouble();
  }

  @override
  void didUpdateWidget(covariant ScanFilterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.radiusMiles - widget.radiusMiles).abs() > 0.05) {
      _radiusDragValue = widget.radiusMiles;
    }
    if (oldWidget.dishPoolSize != widget.dishPoolSize) {
      _poolDragValue = widget.dishPoolSize.toDouble();
    }
    if (oldWidget.restaurantPoolSize != widget.restaurantPoolSize) {
      _restaurantPoolDragValue = widget.restaurantPoolSize.toDouble();
    }
    if ((oldWidget.minRating - widget.minRating).abs() > 0.05) {
      _ratingDragValue = widget.minRating;
    }
    if (oldWidget.minReviewCount != widget.minReviewCount) {
      _reviewDragValue = widget.minReviewCount.toDouble();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.spinMode == SpinMode.cuisine) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDishMode = widget.spinMode == SpinMode.dish;
    final displayRadius = _radiusDragValue.round();
    final displayPool = _poolDragValue.round();

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF261C1C) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark ? Colors.white12 : const Color(0xFFFECACA),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(isDark ? 30 : 8),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Radius Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.near_me_rounded, size: 15, color: AppTheme.primary),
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
                        '$displayRadius mi',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (widget.onRefreshLocation != null) ...[
                      const SizedBox(width: 5),
                      InkWell(
                        onTap: widget.onRefreshLocation,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white12 : Colors.black.withAlpha(8),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark ? Colors.white24 : Colors.black12,
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.my_location_rounded,
                                size: 11,
                                color: isDark ? Colors.white70 : AppTheme.primary,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                'GPS',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white70 : AppTheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final preset in _radiusPresets) ...[
                      _buildRadiusPresetPill(preset),
                      if (preset != _radiusPresets.last) const SizedBox(width: 4),
                    ],
                  ],
                ),
              ],
            ),
            _buildSliderTheme(
              context: context,
              child: Semantics(
                slider: true,
                label: 'Search radius in miles',
                value: '$displayRadius miles',
                child: Slider(
                  value: _radiusDragValue.clamp(1.0, 40.0),
                  min: 1.0,
                  max: 40.0,
                  divisions: 39,
                  onChanged: (val) {
                    setState(() {
                      _radiusDragValue = val;
                    });
                  },
                  onChangeEnd: (val) {
                    widget.onRadiusChanged(val);
                  },
                ),
              ),
            ),

            if (widget.isGoogleMode) ...[
              // Subtle Divider
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Divider(
                  height: 1,
                  thickness: 0.8,
                  color: isDark ? Colors.white10 : const Color(0xFFFEE2E2),
                ),
              ),

              // Rating Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                      const SizedBox(width: 4),
                      Text(
                        'Rating:',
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
                          color: _ratingDragValue <= 0.05 ? Colors.grey.shade600 : Colors.amber.shade800,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _ratingDragValue <= 0.05 ? 'Any' : '${_ratingDragValue.toStringAsFixed(1)}★',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final preset in _ratingPresets) ...[
                        _buildRatingPresetPill(preset),
                        if (preset != _ratingPresets.last) const SizedBox(width: 3),
                      ],
                    ],
                  ),
                ],
              ),
              _buildSliderTheme(
                context: context,
                child: Semantics(
                  slider: true,
                  label: 'Minimum star rating',
                  value: _ratingDragValue <= 0.05 ? 'Any rating' : '${_ratingDragValue.toStringAsFixed(1)} stars',
                  child: Slider(
                    value: _ratingDragValue.clamp(0.0, 5.0),
                    min: 0.0,
                    max: 5.0,
                    divisions: 50,
                    onChanged: (val) {
                      setState(() {
                        _ratingDragValue = (val * 10).round() / 10.0;
                      });
                    },
                    onChangeEnd: (val) {
                      final rounded = (val * 10).round() / 10.0;
                      widget.onMinRatingChanged?.call(rounded);
                    },
                  ),
                ),
              ),

              // Subtle Divider
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Divider(
                  height: 1,
                  thickness: 0.8,
                  color: isDark ? Colors.white10 : const Color(0xFFFEE2E2),
                ),
              ),

              // Review Count Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.rate_review_rounded, size: 15, color: AppTheme.primary),
                      const SizedBox(width: 4),
                      Text(
                        'Reviews:',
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
                          color: _reviewDragValue.round() == 0 ? Colors.grey.shade600 : AppTheme.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _reviewDragValue.round() == 0 ? 'Any' : '${_reviewDragValue.round()}+',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final preset in _reviewPresets) ...[
                        _buildReviewPresetPill(preset),
                        if (preset != _reviewPresets.last) const SizedBox(width: 3),
                      ],
                    ],
                  ),
                ],
              ),
              _buildSliderTheme(
                context: context,
                child: Semantics(
                  slider: true,
                  label: 'Minimum review count',
                  value: _reviewDragValue.round() == 0 ? 'Any reviews' : '${_reviewDragValue.round()} reviews or more',
                  child: Slider(
                    value: _reviewDragValue.clamp(0.0, 500.0),
                    min: 0.0,
                    max: 500.0,
                    divisions: 50,
                    onChanged: (val) {
                      setState(() {
                        _reviewDragValue = (val / 10).round() * 10.0;
                      });
                    },
                    onChangeEnd: (val) {
                      final rounded = (val / 10).round() * 10;
                      widget.onMinReviewCountChanged?.call(rounded);
                    },
                  ),
                ),
              ),
            ],
            if (widget.spinMode == SpinMode.restaurant) ...[
              // Subtle Divider
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Divider(
                  height: 1,
                  thickness: 0.8,
                  color: isDark ? Colors.white10 : const Color(0xFFFEE2E2),
                ),
              ),

              // Restaurant Pool Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.storefront_rounded, size: 15, color: AppTheme.primary),
                      const SizedBox(width: 5),
                      Text(
                        'Restaurants:',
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
                          '${_restaurantPoolDragValue.round()}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final count in _restaurantPoolPresets) ...[
                        _buildRestaurantPoolPresetPill(count),
                        if (count != _restaurantPoolPresets.last) const SizedBox(width: 4),
                      ],
                    ],
                  ),
                ],
              ),
              _buildSliderTheme(
                context: context,
                child: Semantics(
                  slider: true,
                  label: 'Number of restaurants to randomize on wheel',
                  value: '${_restaurantPoolDragValue.round()} restaurants',
                  child: Slider(
                    value: _restaurantPoolDragValue.clamp(2.0, 20.0),
                    min: 2.0,
                    max: 20.0,
                    divisions: 18,
                    onChanged: (val) {
                      final oldRound = _restaurantPoolDragValue.round();
                      final newRound = val.round();
                      setState(() {
                        _restaurantPoolDragValue = val;
                      });
                      if (oldRound != newRound) {
                        widget.onRestaurantPoolSizeChanged?.call(newRound);
                      }
                    },
                    onChangeEnd: (val) {
                      widget.onRestaurantPoolSizeChanged?.call(val.round());
                    },
                  ),
                ),
              ),
            ] else if (isDishMode) ...[
              // Subtle Divider
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Divider(
                  height: 1,
                  thickness: 0.8,
                  color: isDark ? Colors.white10 : const Color(0xFFFEE2E2),
                ),
              ),

              // Dish Pool Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.tune_rounded, size: 15, color: AppTheme.primary),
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
                          '$displayPool',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final count in _poolPresets) ...[
                        _buildPoolPresetPill(count),
                        if (count != _poolPresets.last) const SizedBox(width: 4),
                      ],
                    ],
                  ),
                ],
              ),
              _buildSliderTheme(
                context: context,
                child: Semantics(
                  slider: true,
                  label: 'Number of dishes to randomize on wheel',
                  value: '$displayPool dishes',
                  child: Slider(
                    value: _poolDragValue.clamp(2.0, 100.0),
                    min: 2.0,
                    max: 100.0,
                    divisions: 98,
                    onChanged: (val) {
                      setState(() {
                        _poolDragValue = val;
                      });
                    },
                    onChangeEnd: (val) {
                      widget.onDishPoolChanged(val.round());
                    },
                  ),
                ),
              ),

              // Subtle Divider
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Divider(
                  height: 1,
                  thickness: 0.8,
                  color: isDark ? Colors.white10 : const Color(0xFFFEE2E2),
                ),
              ),

              // Bento Cuisine Filter Row
              Row(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.restaurant_menu_rounded, size: 15, color: AppTheme.primary),
                      const SizedBox(width: 5),
                      Text(
                        'Cuisine:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppTheme.darkTextPrimary.withAlpha(220) : AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildCuisineButton(context, isDark),
                  ),
                  if (_effectiveSelectedCuisines.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    _buildClearButton(isDark),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Set<String> get _effectiveSelectedCuisines {
    if (widget.selectedCuisines != null) {
      return widget.selectedCuisines!;
    }
    if (widget.selectedCuisine != null && widget.selectedCuisine!.isNotEmpty) {
      return widget.selectedCuisine!
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet();
    }
    return const <String>{};
  }

  Widget _buildRadiusPresetPill(double miles) {
    final isSelected = (widget.radiusMiles.round() == miles.round());
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final int display = miles.round();

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Set search radius to $display miles',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            _radiusDragValue = miles;
          });
          widget.onRadiusChanged(miles);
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
            '$display',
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

  Widget _buildPoolPresetPill(int count) {
    final isSelected = widget.dishPoolSize == count;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Set pool size to $count dishes',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            _poolDragValue = count.toDouble();
          });
          widget.onDishPoolChanged(count);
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

  Widget _buildRestaurantPoolPresetPill(int count) {
    final isSelected = widget.restaurantPoolSize == count;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Set restaurant pool size to $count',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            _restaurantPoolDragValue = count.toDouble();
          });
          widget.onRestaurantPoolSizeChanged?.call(count);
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

  Widget _buildRatingPresetPill(double rating) {
    final isSelected = (_ratingDragValue - rating).abs() < 0.05;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = rating == 0 ? 'Any' : rating.toStringAsFixed(1);

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Set minimum rating to $label',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            _ratingDragValue = rating;
          });
          widget.onMinRatingChanged?.call(rating);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: isSelected
                ? (rating > 0 ? Colors.amber.shade800 : AppTheme.primary)
                : (isDark ? Colors.white10 : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? (rating > 0 ? Colors.amber.shade800 : AppTheme.primary)
                  : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
              width: 0.8,
            ),
          ),
          child: Text(
            label,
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

  Widget _buildReviewPresetPill(int count) {
    final isSelected = _reviewDragValue.round() == count;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = count == 0 ? 'Any' : '$count';

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Set minimum reviews to $label',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            _reviewDragValue = count.toDouble();
          });
          widget.onMinReviewCountChanged?.call(count);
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
            label,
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

  void _openCuisineModal(BuildContext context) {
    CuisineSelectionSheet.show(
      context,
      availableCuisines: widget.cuisines,
      initialSelectedCuisines: _effectiveSelectedCuisines,
      onApply: (newSelected) {
        widget.onCuisinesChanged?.call(newSelected);
        if (newSelected.isEmpty) {
          widget.onCuisineSelected(null);
        } else if (newSelected.length == 1) {
          widget.onCuisineSelected(newSelected.first);
        } else {
          widget.onCuisineSelected(newSelected.join(','));
        }
      },
    );
  }

  Widget _buildCuisineButton(BuildContext context, bool isDark) {
    final selected = _effectiveSelectedCuisines;
    final bool hasSelection = selected.isNotEmpty;

    String displayText;
    Widget leadingWidget;

    if (!hasSelection) {
      displayText = 'All Cuisines';
      leadingWidget = const Icon(Icons.tune_rounded, size: 14, color: AppTheme.primary);
    } else if (selected.length == 1) {
      final cuisine = selected.first;
      displayText = cuisine;
      leadingWidget = Text(_getEmoji(cuisine), style: const TextStyle(fontSize: 14));
    } else {
      displayText = selected.join(', ');
      leadingWidget = Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: AppTheme.primary,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '${selected.length}',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label: hasSelection
          ? 'Selected cuisines: $displayText. Tap to change cuisines.'
          : 'All Cuisines selected. Tap to filter by cuisines.',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openCuisineModal(context),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: hasSelection
                  ? AppTheme.primary.withAlpha(isDark ? 30 : 15)
                  : (isDark ? Colors.white.withAlpha(8) : const Color(0xFFF8FAFC)),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: hasSelection
                    ? AppTheme.primary.withAlpha(160)
                    : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                width: 0.9,
              ),
            ),
            child: Row(
              children: [
                leadingWidget,
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    displayText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: hasSelection ? FontWeight.w700 : FontWeight.w600,
                      color: hasSelection
                          ? (isDark ? const Color(0xFFFCA5A5) : AppTheme.primary)
                          : (isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: hasSelection ? AppTheme.primary : (isDark ? Colors.white54 : AppTheme.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClearButton(bool isDark) {
    return Semantics(
      button: true,
      label: 'Clear selected cuisine',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            widget.onCuisinesChanged?.call(const {});
            widget.onCuisineSelected(null);
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.close_rounded, size: 13, color: AppTheme.primary),
                const SizedBox(width: 3),
                const Text(
                  'Clear',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getEmoji(String cuisine) => getCuisineEmoji(cuisine);

  Widget _buildSliderTheme({required BuildContext context, required Widget child}) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: AppTheme.primary,
        inactiveTrackColor: AppTheme.primary.withAlpha(35),
        thumbColor: AppTheme.primary,
        overlayColor: AppTheme.primary.withAlpha(25),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        trackHeight: 3.0,
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
      ),
      child: child,
    );
  }
}
