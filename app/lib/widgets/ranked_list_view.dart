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
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: candidates.length,
      itemBuilder: (context, index) {
        final c = candidates[index];
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Semantics(
            button: onCandidateSelected != null,
            label: '${c.title}, rating ${c.rating.toStringAsFixed(1)}',
            child: ListTile(
              onTap: onCandidateSelected != null ? () => onCandidateSelected!(c) : null,
              leading: CircleAvatar(
                backgroundColor: isDark ? AppTheme.darkBackground : AppTheme.background,
                child: Text(
                  '#${index + 1}',
                  style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
                ),
              ),
            title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(c.subtitle),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (c.price != null && c.price! > 0) ...[
                  Text(
                    '\$${c.price!.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.secondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                const Icon(Icons.star, color: Colors.amber, size: 18),
                const SizedBox(width: 4),
                Text(
                  c.rating.toStringAsFixed(1),
                  style: const TextStyle(fontWeight: FontWeight.bold),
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

