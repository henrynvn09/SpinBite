import 'package:flutter/material.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/theme/app_theme.dart';

class RankedListView extends StatelessWidget {
  final List<WheelCandidate> candidates;
  final ValueChanged<WheelCandidate>? onCandidateSelected;

  const RankedListView({
    super.key,
    required this.candidates,
    this.onCandidateSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (candidates.isEmpty) {
      return const Center(child: Text('No places found'));
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: candidates.length,
      itemBuilder: (context, index) {
        final c = candidates[index];
        final rank = index + 1;

        // Visual rank tier badges
        Color rankBg;
        Color rankText;
        if (rank == 1) {
          rankBg = isDark ? const Color(0xFF452205) : const Color(0xFFFEF3C7);
          rankText = const Color(0xFFD97706);
        } else if (rank == 2) {
          rankBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
          rankText = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
        } else if (rank == 3) {
          rankBg = isDark ? const Color(0xFF3B170B) : const Color(0xFFFFEDD5);
          rankText = const Color(0xFFC2410C);
        } else {
          rankBg = isDark ? AppTheme.darkBackground : AppTheme.background;
          rankText = AppTheme.primary;
        }

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 1.5,
          color: isDark ? const Color(0xFF261C1C) : Colors.white,
          shadowColor: Colors.black.withAlpha(isDark ? 40 : 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: isDark ? Colors.white12 : const Color(0xFFF0E4DC),
              width: 1.0,
            ),
          ),
          child: Semantics(
            button: onCandidateSelected != null,
            label: '${c.title}, rating ${c.rating.toStringAsFixed(1)}',
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              onTap: onCandidateSelected != null ? () => onCandidateSelected!(c) : null,
              leading: CircleAvatar(
                backgroundColor: rankBg,
                radius: 20,
                child: Text(
                  '#$rank',
                  style: TextStyle(
                    color: rankText,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ),
              title: Text(
                c.title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15.5,
                  letterSpacing: -0.2,
                  color: isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary,
                ),
              ),
              subtitle: Text(
                c.subtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark ? Colors.white70 : AppTheme.textMuted,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (c.price != null && c.price! > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.secondary.withAlpha(isDark ? 35 : 18),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '\$${c.price!.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.secondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.amber.withAlpha(isDark ? 35 : 20),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded, color: Colors.amber, size: 16),
                        const SizedBox(width: 3),
                        Text(
                          c.rating.toStringAsFixed(1),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary,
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
      },
    );
  }
}
