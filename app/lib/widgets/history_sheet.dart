import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/theme/app_theme.dart';

class HistorySheet extends ConsumerStatefulWidget {
  final int initialTabIndex;

  const HistorySheet({super.key, this.initialTabIndex = 0});

  static void show(BuildContext context, {int initialTabIndex = 0}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.75,
        child: HistorySheet(initialTabIndex: initialTabIndex),
      ),
    );
  }

  @override
  ConsumerState<HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends ConsumerState<HistorySheet> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openMap(String mapUrl) async {
    if (mapUrl.isEmpty) return;
    try {
      final uri = Uri.parse(mapUrl);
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
        final uri = Uri.parse(mapUrl);
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(wheelProvider);
    final history = state.history;
    final bookmarks = state.bookmarks;
    final notifier = ref.read(wheelProvider.notifier);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary;
    final mutedColor = isDark ? Colors.white70 : AppTheme.textMuted;
    final dragHandleColor = isDark ? Colors.white24 : Colors.grey.shade300;
    final cardBorder = isDark ? Colors.white12 : AppTheme.border;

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
            const SizedBox(height: 12),
            // Segmented Tab Header
            Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(16),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                labelColor: Colors.white,
                unselectedLabelColor: mutedColor,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                tabs: [
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.history, size: 18),
                        const SizedBox(width: 6),
                        Text('History (${history.length})'),
                      ],
                    ),
                  ),
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.bookmark, size: 18),
                        const SizedBox(width: 6),
                        Text('Saved Places (${bookmarks.length})'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: History
                  Column(
                    children: [
                      if (history.isNotEmpty)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.secondary,
                              minimumSize: const Size(48, 48),
                            ),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Clear All'),
                            onPressed: () async {
                              await ref.read(historyServiceProvider).clearHistory();
                              notifier.loadHistoryAndBookmarks();
                            },
                          ),
                        ),
                      Expanded(
                        child: history.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primary.withAlpha(isDark ? 30 : 16),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.history_toggle_off_rounded,
                                          size: 32,
                                          color: AppTheme.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'No spin history yet.\nGive the wheel a spin!',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: mutedColor,
                                          fontSize: 14.5,
                                          height: 1.4,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : ListView.builder(
                                itemCount: history.length,
                                itemBuilder: (context, index) {
                                  final item = history[index];
                                  return Card(
                                    key: ValueKey('history_${item.id}_$index'),
                                    margin: const EdgeInsets.only(bottom: 10),
                                    color: isDark ? const Color(0xFF261C1C) : Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      side: BorderSide(
                                        color: cardBorder,
                                        width: 1.0,
                                      ),
                                    ),
                                    elevation: 1,
                                    shadowColor: Colors.black.withAlpha(isDark ? 30 : 8),
                                    child: ListTile(
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                      title: Text(
                                        item.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                          letterSpacing: -0.2,
                                          color: textColor,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${item.mode.label} • ${item.spunAt.hour.toString().padLeft(2, '0')}:${item.spunAt.minute.toString().padLeft(2, '0')}',
                                        style: TextStyle(color: mutedColor, fontSize: 12.5),
                                      ),
                                      trailing: item.mapUrl.isNotEmpty
                                          ? IconButton(
                                              icon: const Icon(Icons.map_rounded, color: AppTheme.primary),
                                              tooltip: 'Open in Maps',
                                              onPressed: () => _openMap(item.mapUrl),
                                            )
                                          : null,
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                  // Tab 2: Saved Places (Bookmarks)
                  bookmarks.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accent.withAlpha(isDark ? 30 : 16),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.bookmark_border_rounded,
                                    size: 32,
                                    color: AppTheme.accent,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No saved places yet.\nTap the bookmark icon on any winning place to save it!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: mutedColor,
                                    fontSize: 14.5,
                                    height: 1.4,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: bookmarks.length,
                          itemBuilder: (context, index) {
                            final candidate = bookmarks[index];
                            return Card(
                              key: ValueKey('bookmark_${candidate.id}'),
                              margin: const EdgeInsets.only(bottom: 10),
                              color: isDark ? const Color(0xFF261C1C) : Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                                side: BorderSide(
                                  color: cardBorder,
                                  width: 1.0,
                                ),
                              ),
                              elevation: 1,
                              shadowColor: Colors.black.withAlpha(isDark ? 30 : 8),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                title: Text(
                                  candidate.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    letterSpacing: -0.2,
                                    color: textColor,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (candidate.subtitle.isNotEmpty)
                                      Text(
                                        candidate.subtitle,
                                        style: TextStyle(color: mutedColor, fontSize: 12),
                                      ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(Icons.star_rounded, color: Colors.amber, size: 16),
                                        const SizedBox(width: 4),
                                        Text(
                                          candidate.rating.toStringAsFixed(1),
                                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: textColor),
                                        ),
                                        if (candidate.price != null && candidate.price! > 0) ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            '\$${candidate.price!.toStringAsFixed(0)}',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.secondary),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (candidate.mapUrl.isNotEmpty)
                                      IconButton(
                                        icon: const Icon(Icons.map_rounded, color: AppTheme.primary),
                                        tooltip: 'Open in Maps',
                                        onPressed: () => _openMap(candidate.mapUrl),
                                      ),
                                    IconButton(
                                      icon: const Icon(Icons.bookmark, color: AppTheme.primary),
                                      tooltip: 'Remove bookmark',
                                      onPressed: () {
                                        notifier.toggleBookmark(candidate);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
