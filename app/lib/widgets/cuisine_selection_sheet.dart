import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/theme/app_theme.dart';

class CuisineSelectionSheet extends StatefulWidget {
  final List<String> availableCuisines;
  final Set<String> initialSelectedCuisines;
  final ValueChanged<Set<String>> onApply;

  const CuisineSelectionSheet({
    super.key,
    required this.availableCuisines,
    required this.initialSelectedCuisines,
    required this.onApply,
  });

  static Future<void> show(
    BuildContext context, {
    required List<String> availableCuisines,
    required Set<String> initialSelectedCuisines,
    required ValueChanged<Set<String>> onApply,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CuisineSelectionSheet(
        availableCuisines: availableCuisines,
        initialSelectedCuisines: initialSelectedCuisines,
        onApply: onApply,
      ),
    );
  }

  @override
  State<CuisineSelectionSheet> createState() => _CuisineSelectionSheetState();
}

class _CuisineSelectionSheetState extends State<CuisineSelectionSheet> {
  late Set<String> _selected;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  static const Map<String, String> _cuisineEmojis = {
    'Vietnamese': '🍜',
    'Mexican': '🌮',
    'Italian': '🍕',
    'Japanese': '🍣',
    'Thai': '🍲',
    'American': '🍔',
    'BBQ': '🍖',
    'Indian': '🍛',
    'Korean': '🥘',
    'Mediterranean': '🧆',
    'Chinese': '🥡',
    'Greek': '🥗',
    'French': '🥐',
  };

  @override
  void initState() {
    super.initState();
    _selected = Set<String>.from(widget.initialSelectedCuisines);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _getEmoji(String cuisine) {
    for (final entry in _cuisineEmojis.entries) {
      if (cuisine.toLowerCase().contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }
    return '🍽️';
  }

  void _toggleCuisine(String cuisine) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selected.contains(cuisine)) {
        _selected.remove(cuisine);
      } else {
        _selected.add(cuisine);
      }
    });
  }

  void _selectAll() {
    HapticFeedback.selectionClick();
    setState(() {
      _selected = Set<String>.from(widget.availableCuisines);
    });
  }

  void _chooseAllCuisines() {
    HapticFeedback.selectionClick();
    setState(() {
      _selected.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? const Color(0xFF261C1C) : Colors.white;
    final borderColor = isDark ? Colors.white12 : const Color(0xFFFECACA);
    final isAllCuisines = _selected.isEmpty;

    final filteredCuisines = widget.availableCuisines.where((c) {
      if (_searchQuery.isEmpty) return true;
      return c.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return FractionallySizedBox(
      heightFactor: 0.82,
      child: Container(
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: borderColor, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(isDark ? 80 : 25),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              // Drag Handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 8),
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Sheet Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withAlpha(25),
                        shape: BoxShape.circle,
                      ),
                      child: const Text('🍜', style: TextStyle(fontSize: 16)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Filter Cuisines',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Choose all cuisines or select multiple',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? AppTheme.darkTextPrimary.withAlpha(150) : AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 22),
                      color: isDark ? Colors.white70 : AppTheme.textMuted,
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, thickness: 0.8),

              // Search & Quick Action Controls
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Column(
                  children: [
                    // Search Input Field
                    Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withAlpha(12) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                          width: 0.8,
                        ),
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) => setState(() => _searchQuery = val.trim()),
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search cuisines...',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.white38 : AppTheme.textMuted,
                          ),
                          prefixIcon: const Icon(Icons.search_rounded, size: 18, color: AppTheme.primary),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 16),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Quick Selection Chips Row
                    Row(
                      children: [
                        // "All Cuisines" Master Button
                        Expanded(
                          child: InkWell(
                            onTap: _chooseAllCuisines,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              height: 38,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isAllCuisines
                                    ? AppTheme.primary
                                    : (isDark ? Colors.white.withAlpha(8) : const Color(0xFFF8FAFC)),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isAllCuisines
                                      ? AppTheme.primary
                                      : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                                  width: 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isAllCuisines ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                    size: 15,
                                    color: isAllCuisines ? Colors.white : AppTheme.textMuted,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'All Cuisines',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: isAllCuisines ? Colors.white : (isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.primary,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: const Size(40, 36),
                          ),
                          icon: const Icon(Icons.done_all_rounded, size: 16),
                          label: const Text('Select All', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          onPressed: _selectAll,
                        ),
                        if (_selected.isNotEmpty) ...[
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.secondary,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              minimumSize: const Size(40, 36),
                            ),
                            onPressed: _chooseAllCuisines,
                            child: const Text('Clear', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, thickness: 0.6),

              // Cuisines Multi-select Grid
              Expanded(
                child: filteredCuisines.isEmpty
                    ? Center(
                        child: Text(
                          'No matching cuisines found',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? AppTheme.darkTextPrimary.withAlpha(160) : AppTheme.textMuted,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: filteredCuisines.length,
                        itemBuilder: (context, index) {
                          final cuisine = filteredCuisines[index];
                          final isSelected = _selected.contains(cuisine);
                          final emoji = _getEmoji(cuisine);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppTheme.primary.withAlpha(isDark ? 30 : 15)
                                  : (isDark ? Colors.white.withAlpha(6) : const Color(0xFFFAFAFA)),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? AppTheme.primary.withAlpha(160)
                                    : (isDark ? Colors.white10 : const Color(0xFFF1F5F9)),
                                width: isSelected ? 1.4 : 0.8,
                              ),
                            ),
                            child: InkWell(
                              onTap: () => _toggleCuisine(cuisine),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                child: Row(
                                  children: [
                                    Text(emoji, style: const TextStyle(fontSize: 18)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        cuisine,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                          color: isSelected
                                              ? (isDark ? const Color(0xFFFCA5A5) : AppTheme.primary)
                                              : (isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary),
                                        ),
                                      ),
                                    ),
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 150),
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: isSelected ? AppTheme.primary : Colors.transparent,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isSelected ? AppTheme.primary : (isDark ? Colors.white30 : const Color(0xFFCBD5E1)),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: isSelected
                                          ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),

              // Bottom Sticky Action Bar
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  border: Border(
                    top: BorderSide(
                      color: isDark ? Colors.white12 : const Color(0xFFF1F5F9),
                      width: 1.0,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isAllCuisines ? 'All Cuisines Included' : '${_selected.length} Cuisines Selected',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            isAllCuisines
                                ? 'No restrictions on dish origins'
                                : 'Only dishes matching selected cuisines',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: isDark ? AppTheme.darkTextPrimary.withAlpha(150) : AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 2,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        widget.onApply(_selected);
                        Navigator.of(context).pop();
                      },
                      child: Text(
                        isAllCuisines ? 'Apply (All)' : 'Apply (${_selected.length})',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
