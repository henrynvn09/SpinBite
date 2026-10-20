import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:app/config/feature_flags.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/theme/app_theme.dart';

import 'package:flutter/services.dart';

class WinnerModal extends StatefulWidget {
  final WheelCandidate winner;
  final VoidCallback onRespin;
  final VoidCallback onVetoAndRespin;
  final ValueChanged<String>? onBridgeAction; // e.g. switch mode
  final VoidCallback? onBookmark;
  final bool isBookmarked;

  const WinnerModal({
    super.key,
    required this.winner,
    required this.onRespin,
    required this.onVetoAndRespin,
    this.onBridgeAction,
    this.onBookmark,
    this.isBookmarked = false,
  });

  @override
  State<WinnerModal> createState() => _WinnerModalState();
}

class _WinnerModalState extends State<WinnerModal>
    with SingleTickerProviderStateMixin {
  late bool _isBookmarked;
  late AnimationController _bounceController;
  late Animation<double> _bounceAnimation;

  @override
  void initState() {
    super.initState();
    _isBookmarked = widget.isBookmarked;
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _bounceAnimation = CurvedAnimation(
      parent: _bounceController,
      curve: Curves.elasticOut,
    );
    _bounceController.forward();
  }

  @override
  void dispose() {
    _bounceController.dispose();
    super.dispose();
  }

  Future<void> _openMap() async {
    String rawUrl = widget.winner.mapUrl;
    if (rawUrl.isEmpty) {
      final title = widget.winner.title.trim();
      final subtitle = widget.winner.subtitle.trim();
      String queryText = title;
      if (subtitle.isNotEmpty && !subtitle.contains(RegExp(r'\$\d+'))) {
        queryText = '$title, $subtitle';
      }
      rawUrl = 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(queryText)}';
    }
    if (rawUrl.isEmpty) return;
    try {
      final uri = Uri.parse(rawUrl);
      if (await canLaunchUrl(uri)) {
        final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!launched) {
          await launchUrl(uri, mode: LaunchMode.platformDefault);
        }
      } else {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      try {
        final uri = Uri.parse(rawUrl);
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppTheme.darkSurface : Colors.white;
    final textColor = isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary;
    final mutedColor = isDark ? Colors.white70 : AppTheme.textMuted;
    final dragHandleColor = isDark ? Colors.white24 : Colors.grey.shade300;
    final celebrationBg = isDark ? AppTheme.darkBackground : AppTheme.background;
    final secondaryBorder = isDark ? Colors.white24 : AppTheme.border;
    final winner = widget.winner;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: dragHandleColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          // Celebration Icon and Bookmark button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(width: 48),
              ScaleTransition(
                scale: _bounceAnimation,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: celebrationBg,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark ? Colors.white12 : const Color(0xFFFECACA),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.accent.withAlpha(isDark ? 50 : 30),
                        blurRadius: 20,
                        spreadRadius: 2,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Text('🎉', style: TextStyle(fontSize: 40)),
                ),
              ),
              if (widget.onBookmark != null)
                IconButton(
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      _isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                      key: ValueKey<bool>(_isBookmarked),
                      color: _isBookmarked ? AppTheme.primary : mutedColor,
                      size: 28,
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      _isBookmarked = !_isBookmarked;
                    });
                    HapticFeedback.selectionClick();
                    widget.onBookmark?.call();
                  },
                )
              else
                const SizedBox(width: 48),
            ],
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
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          if (winner.subtitle.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              winner.subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: mutedColor),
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
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: textColor,
                ),
              ),
              if (winner.reviewCount > 0) ...[
                const SizedBox(width: 4),
                Text(
                  '(${winner.reviewCount})',
                  style: TextStyle(color: mutedColor, fontSize: 13),
                ),
              ],
              if (winner.price != null && winner.price! > 0) ...[
                const SizedBox(width: 8),
                Text(
                  '•',
                  style: TextStyle(color: isDark ? Colors.white38 : Colors.grey.shade400),
                ),
                const SizedBox(width: 8),
                Text(
                  '\$${winner.price!.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppTheme.secondary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),

          // Contextual Action Bridge
          if (winner.mode == 'cuisine') ...[
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shadowColor: AppTheme.primary.withAlpha(80),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                icon: const Icon(Icons.restaurant_menu),
                label: Text('Spin ${winner.title} Dishes', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                onPressed: () {
                  Navigator.pop(context);
                  widget.onBridgeAction?.call('dish');
                },
              ),
            ),
          ] else if (winner.mode == 'dish') ...[
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shadowColor: AppTheme.primary.withAlpha(80),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                icon: const Icon(Icons.storefront),
                label: const Text('Find Restaurants Serving This', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                onPressed: () {
                  Navigator.pop(context);
                  widget.onBridgeAction?.call('restaurant');
                },
              ),
            ),
            if (winner.mapUrl.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textColor,
                    side: BorderSide(color: secondaryBorder),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: const Text('Open in Google Maps', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  onPressed: _openMap,
                ),
              ),
            ],
          ] else if (winner.mode == 'restaurant' || winner.mapUrl.isNotEmpty) ...[
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shadowColor: AppTheme.primary.withAlpha(80),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                icon: const Icon(Icons.map),
                label: const Text('Open in Google Maps', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                onPressed: _openMap,
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Secondary actions: Re-spin & Veto
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textColor,
                    side: BorderSide(color: secondaryBorder),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Spin Again', style: TextStyle(fontWeight: FontWeight.w700)),
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onRespin();
                  },
                ),
              ),
              if (FeatureFlags.enableVetoAction) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? Colors.red.shade300 : Colors.red.shade700,
                      side: BorderSide(color: isDark ? Colors.red.shade700 : Colors.red.shade200),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.block, size: 18),
                    label: const Text('Veto & Spin', style: TextStyle(fontWeight: FontWeight.w700)),
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onVetoAndRespin();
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

