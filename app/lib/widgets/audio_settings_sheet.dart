import 'package:flutter/material.dart';
import 'package:app/services/sound_service.dart';
import 'package:app/theme/app_theme.dart';

class AudioSettingsSheet extends StatelessWidget {
  const AudioSettingsSheet({super.key});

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
        child: const AudioSettingsSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary;
    final mutedColor = isDark ? Colors.white70 : AppTheme.textMuted;
    final dragHandleColor = isDark ? Colors.white24 : Colors.grey.shade300;
    final dividerColor = isDark ? Colors.white12 : AppTheme.border;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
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
              const SizedBox(height: 16),
              Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_rounded, color: textColor, size: 22),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withAlpha(isDark ? 40 : 20),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.volume_up_rounded, color: AppTheme.primary, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Audio Effects',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ValueListenableBuilder<bool>(
                valueListenable: SoundService.instance.soundEnabled,
                builder: (context, masterEnabled, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Sound Effects',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      subtitle: Text(
                        'Master switch for all audio playback',
                        style: TextStyle(fontSize: 11.5, color: mutedColor),
                      ),
                      value: masterEnabled,
                      activeThumbColor: AppTheme.primary,
                      onChanged: (val) => SoundService.instance.setSoundEnabled(val),
                    ),
                    const SizedBox(height: 8),
                    Divider(color: dividerColor),
                    const SizedBox(height: 8),
                    if (masterEnabled) ...[
                      ValueListenableBuilder<bool>(
                        valueListenable: SoundService.instance.ticksEnabled,
                        builder: (context, ticks, _) => SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            'Wheel Ticks & Settle',
                            style: TextStyle(fontSize: 14, color: textColor),
                          ),
                          subtitle: Text(
                            'Click sounds as the wheel rotates and stops',
                            style: TextStyle(fontSize: 11, color: mutedColor),
                          ),
                          value: ticks,
                          activeThumbColor: AppTheme.primary,
                          onChanged: (val) => SoundService.instance.setTicksEnabled(val),
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: SoundService.instance.spinLaunchEnabled,
                        builder: (context, launch, _) => SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            'Spin Launch & Windup',
                            style: TextStyle(fontSize: 14, color: textColor),
                          ),
                          subtitle: Text(
                            'Whoosh, rattle, and power charge hum',
                            style: TextStyle(fontSize: 11, color: mutedColor),
                          ),
                          value: launch,
                          activeThumbColor: AppTheme.primary,
                          onChanged: (val) => SoundService.instance.setSpinLaunchEnabled(val),
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: SoundService.instance.winChimeEnabled,
                        builder: (context, win, _) => SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            'Winner Fanfare',
                            style: TextStyle(fontSize: 14, color: textColor),
                          ),
                          subtitle: Text(
                            'Celebration chime when a winner is chosen',
                            style: TextStyle(fontSize: 11, color: mutedColor),
                          ),
                          value: win,
                          activeThumbColor: AppTheme.primary,
                          onChanged: (val) => SoundService.instance.setWinChimeEnabled(val),
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: SoundService.instance.popEnabled,
                        builder: (context, pop, _) => SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            'Button Clicks & Pops',
                            style: TextStyle(fontSize: 14, color: textColor),
                          ),
                          subtitle: Text(
                            'Pop feedback on veto and actions',
                            style: TextStyle(fontSize: 11, color: mutedColor),
                          ),
                          value: pop,
                          activeThumbColor: AppTheme.primary,
                          onChanged: (val) => SoundService.instance.setPopEnabled(val),
                        ),
                      ),
                    ] else
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Audio is currently muted. Turn on sound effects above to enable individual choices.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: mutedColor,
                            fontStyle: FontStyle.italic,
                          ),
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
