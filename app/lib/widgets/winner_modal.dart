import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:app/config/feature_flags.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/theme/app_theme.dart';

class WinnerModal extends StatelessWidget {
  final WheelCandidate winner;
  final VoidCallback onRespin;
  final VoidCallback onVetoAndRespin;
  final ValueChanged<String>? onBridgeAction; // e.g. switch mode

  const WinnerModal({
    super.key,
    required this.winner,
    required this.onRespin,
    required this.onVetoAndRespin,
    this.onBridgeAction,
  });

  Future<void> _openMap() async {
    if (winner.mapUrl.isEmpty) return;
    final uri = Uri.parse(winner.mapUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          // Celebration Icon
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.background,
              shape: BoxShape.circle,
            ),
            child: const Text('🎉', style: TextStyle(fontSize: 40)),
          ),
          const SizedBox(height: 16),
          Text(
            'We Have a Winner!',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.accent,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            winner.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          if (winner.subtitle.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              winner.subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: AppTheme.textMuted),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.star, color: Colors.amber, size: 20),
              const SizedBox(width: 4),
              Text(
                winner.rating.toStringAsFixed(1),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              if (winner.reviewCount > 0) ...[
                const SizedBox(width: 4),
                Text(
                  '(${winner.reviewCount} reviews)',
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),

          // Contextual Action Bridge
          if (winner.mode == 'cuisine') ...[
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.restaurant_menu),
                label: Text('Spin ${winner.title} Dishes'),
                onPressed: () {
                  Navigator.pop(context);
                  onBridgeAction?.call('dish');
                },
              ),
            ),
          ] else if (winner.mode == 'dish') ...[
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.storefront),
                label: const Text('Find Restaurants Serving This'),
                onPressed: () {
                  Navigator.pop(context);
                  onBridgeAction?.call('restaurant');
                },
              ),
            ),
          ] else if (winner.mapUrl.isNotEmpty) ...[
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.map),
                label: const Text('Open in Google Maps'),
                onPressed: _openMap,
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Secondary actions: Re-spin & Veto
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textPrimary,
                    side: const BorderSide(color: AppTheme.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Spin Again'),
                  onPressed: () {
                    Navigator.pop(context);
                    onRespin();
                  },
                ),
              ),
              if (FeatureFlags.enableVetoAction) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade200),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.block, size: 18),
                    label: const Text('Veto & Spin'),
                    onPressed: () {
                      Navigator.pop(context);
                      onVetoAndRespin();
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
