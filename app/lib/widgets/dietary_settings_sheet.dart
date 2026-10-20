import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/models/dietary_preference.dart';
import 'package:app/providers/theme_provider.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/services/log_service.dart';
import 'package:app/services/sound_service.dart';
import 'package:app/theme/app_theme.dart';
import 'package:app/widgets/audio_settings_sheet.dart';
import 'package:app/widgets/report_problem_modal.dart';

class DietarySettingsSheet extends ConsumerWidget {
  const DietarySettingsSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        child: const DietarySettingsSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(wheelProvider);
    final notifier = ref.read(wheelProvider.notifier);
    final currentThemeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary;
    final mutedColor = isDark ? Colors.white70 : AppTheme.textMuted;
    final dragHandleColor = isDark ? Colors.white24 : Colors.grey.shade300;
    final dividerColor = isDark ? Colors.white12 : AppTheme.border;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: 20),
              Text(
                'Dietary Preferences',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 12),
              for (final pref in DietaryPreference.values)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text(
                          pref == DietaryPreference.halal
                              ? '🌙'
                              : (pref == DietaryPreference.vegetarian ? '🥦' : '🌱'),
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ),
                    title: Text(
                      pref.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: textColor,
                      ),
                    ),
                    value: state.dietaryPreferences.contains(pref.key),
                    activeThumbColor: AppTheme.primary,
                    onChanged: (_) => notifier.toggleDietaryPreference(pref),
                  ),
                ),
              const SizedBox(height: 8),
              Divider(color: dividerColor),
              const SizedBox(height: 8),
              Text(
                'Data Source',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Row(
                  children: [
                    Icon(
                      Icons.map_rounded,
                      size: 18,
                      color: state.useGoogleMapData ? AppTheme.primary : AppTheme.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Use google map data',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
                subtitle: Text(
                  'Scan live restaurants directly via Google Maps API (auto-activates when outside local coverage)',
                  style: TextStyle(fontSize: 11.5, color: mutedColor),
                ),
                value: state.useGoogleMapData,
                activeThumbColor: AppTheme.primary,
                onChanged: (val) => notifier.setUseGoogleMapData(val),
              ),
              const SizedBox(height: 8),
              Divider(color: dividerColor),
              const SizedBox(height: 8),
              Text(
                'Theme',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1616) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                    width: 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    _buildThemePill(
                      context: context,
                      ref: ref,
                      label: 'Light',
                      icon: Icons.light_mode_rounded,
                      mode: ThemeMode.light,
                      currentMode: currentThemeMode,
                    ),
                    const SizedBox(width: 4),
                    _buildThemePill(
                      context: context,
                      ref: ref,
                      label: 'Dark',
                      icon: Icons.dark_mode_rounded,
                      mode: ThemeMode.dark,
                      currentMode: currentThemeMode,
                    ),
                    const SizedBox(width: 4),
                    _buildThemePill(
                      context: context,
                      ref: ref,
                      label: 'System',
                      icon: Icons.phone_iphone_rounded,
                      mode: ThemeMode.system,
                      currentMode: currentThemeMode,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Divider(color: dividerColor),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.volume_up_rounded, size: 20, color: AppTheme.primary),
                ),
                title: Text(
                  'Audio Effects',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                subtitle: ValueListenableBuilder<bool>(
                  valueListenable: SoundService.instance.soundEnabled,
                  builder: (context, enabled, _) => Text(
                    enabled ? 'Configure wheel ticks, launch windup, and fanfares' : 'All sound effects muted',
                    style: TextStyle(fontSize: 11.5, color: mutedColor),
                  ),
                ),
                trailing: Icon(Icons.chevron_right, size: 20, color: mutedColor),
                onTap: () => AudioSettingsSheet.show(context),
              ),
              const SizedBox(height: 4),
              Divider(color: dividerColor),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.delete_outline, size: 20, color: AppTheme.secondary),
                ),
                title: Text(
                  'Reset spin history',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                  ),
                ),
                trailing: Icon(Icons.chevron_right, size: 20, color: mutedColor),
                onTap: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (dialogCtx) => AlertDialog(
                      title: const Text('Reset Spin History?'),
                      content: const Text(
                        'This will delete all saved spin history from your device.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(true),
                          child: const Text('Reset', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true && context.mounted) {
                    await ref.read(historyServiceProvider).clearHistory();
                    notifier.loadHistoryAndBookmarks();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Spin history reset.'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  }
                },
              ),
              const SizedBox(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.bug_report_outlined, size: 20, color: mutedColor),
                ),
                title: Text(
                  'Report an error',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                  ),
                ),
                trailing: Icon(Icons.chevron_right, size: 20, color: mutedColor),
                onTap: () {
                  LogService.instance.info('UI', 'Triggered report an error from settings.');
                  Navigator.of(context).pop();
                  ReportProblemModal.show(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemePill({
    required BuildContext context,
    required WidgetRef ref,
    required String label,
    required IconData icon,
    required ThemeMode mode,
    required ThemeMode currentMode,
  }) {
    final isSelected = currentMode == mode;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ref.read(themeModeProvider.notifier).setThemeMode(mode);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppTheme.primary.withAlpha(isDark ? 60 : 35),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? Colors.white
                    : (isDark ? AppTheme.darkTextPrimary : AppTheme.textMuted),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? AppTheme.darkTextPrimary : AppTheme.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

