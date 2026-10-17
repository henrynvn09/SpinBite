import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/services/sound_service.dart';
import 'package:app/theme/app_theme.dart';

class SliceManagementSheet extends ConsumerWidget {
  const SliceManagementSheet({super.key});

  static const List<Color> _palette = [
    Color(0xFFDC2626),
    Color(0xFFF87171),
    Color(0xFFB91C1C),
    Color(0xFFEA580C),
    Color(0xFFD97706),
    Color(0xFF450A0A),
    Color(0xFFEF4444),
    Color(0xFFF59E0B),
  ];

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => const FractionallySizedBox(
        heightFactor: 0.7,
        child: SliceManagementSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(wheelProvider);
    final notifier = ref.read(wheelProvider.notifier);
    final pool = state.effectiveCandidatePool;
    final activeCount = state.candidates.length;
    final totalCount = pool.length;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary;
    final mutedColor = isDark ? Colors.white70 : AppTheme.textMuted;
    final dragHandleColor = isDark ? Colors.white24 : Colors.grey.shade300;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: dragHandleColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Manage Wheel Slices',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$activeCount of $totalCount active on wheel (min 2)',
                      style: TextStyle(fontSize: 13, color: mutedColor),
                    ),
                  ],
                ),
                if (state.excludedCandidateIds.isNotEmpty)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.select_all, size: 18),
                    label: const Text('Select All'),
                    onPressed: () {
                      SoundService.instance.playPop();
                      notifier.includeAllCandidates();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: pool.isEmpty
                  ? Center(
                      child: Text(
                        'No candidates to manage.',
                        style: TextStyle(color: mutedColor, fontSize: 15),
                      ),
                    )
                  : ListView.builder(
                      itemCount: pool.length,
                      itemBuilder: (context, index) {
                        final candidate = pool[index];
                        final isIncluded = !state.excludedCandidateIds.contains(candidate.id);
                        final colorDot = _palette[index % _palette.length];

                        return Card(
                          key: ValueKey(candidate.id),
                          margin: const EdgeInsets.only(bottom: 8),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isDark ? Colors.white12 : AppTheme.border,
                            ),
                          ),
                          child: CheckboxListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            value: isIncluded,
                            activeColor: AppTheme.primary,
                            secondary: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: colorDot,
                                shape: BoxShape.circle,
                              ),
                            ),
                            title: Text(
                              candidate.title,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isIncluded ? textColor : mutedColor,
                                decoration: isIncluded ? null : TextDecoration.lineThrough,
                              ),
                            ),
                            subtitle: candidate.subtitle.isNotEmpty
                                ? Text(
                                    candidate.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: mutedColor, fontSize: 12),
                                  )
                                : null,
                            onChanged: (bool? checked) {
                              final success = notifier.toggleCandidateInclusion(candidate.id);
                              if (success) {
                                SoundService.instance.playPop();
                              } else {
                                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('At least 2 options are required on the wheel.'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(
                  'Done',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
