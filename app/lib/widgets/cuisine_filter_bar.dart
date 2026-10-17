import 'package:flutter/material.dart';
import 'package:app/theme/app_theme.dart';

class CuisineFilterBar extends StatelessWidget {
  final List<String> cuisines;
  final String? selectedCuisine;
  final ValueChanged<String?> onCuisineSelected;

  static const List<String> defaultCuisines = [
    'American',
    'BBQ',
    'Chinese',
    'Indian',
    'Italian',
    'Japanese',
    'Korean',
    'Mediterranean',
    'Mexican',
    'Thai',
    'Vietnamese',
  ];

  const CuisineFilterBar({
    super.key,
    required this.cuisines,
    required this.selectedCuisine,
    required this.onCuisineSelected,
  });

  @override
  Widget build(BuildContext context) {
    final list = cuisines.isNotEmpty ? cuisines : defaultCuisines;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              const Text('🍽️', style: TextStyle(fontSize: 13)),
              const SizedBox(width: 6),
              Text(
                'Filter by Cuisine:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppTheme.darkTextPrimary.withAlpha(200) : AppTheme.textMuted,
                  letterSpacing: 0.1,
                ),
              ),
              const Spacer(),
              if (selectedCuisine != null)
                GestureDetector(
                  onTap: () => onCuisineSelected(null),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withAlpha(20),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Clear',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: list.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              if (index == 0) {
                final isSelected = selectedCuisine == null;
                return _buildChip(
                  context: context,
                  label: 'All Cuisines',
                  isSelected: isSelected,
                  onTap: () => onCuisineSelected(null),
                );
              }

              final cuisine = list[index - 1];
              final isSelected = selectedCuisine == cuisine;
              return _buildChip(
                context: context,
                label: cuisine,
                isSelected: isSelected,
                onTap: () => onCuisineSelected(cuisine),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildChip({
    required BuildContext context,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$label cuisine filter',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            gradient: isSelected
                ? const LinearGradient(
                    colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isSelected
                ? null
                : (isDark ? const Color(0xFF261C1C) : Colors.white),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? Colors.transparent
                  : (isDark ? Colors.white12 : const Color(0xFFFECACA)),
              width: 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFFDC2626).withAlpha(70),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withAlpha(isDark ? 30 : 8),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.0,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : (isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary),
            ),
          ),
        ),
      ),
    );
  }
}
