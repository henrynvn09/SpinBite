import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/config/feature_flags.dart';
import 'package:app/models/dietary_preference.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/theme/app_theme.dart';
import 'package:app/services/log_service.dart';
import 'package:app/services/shake_detector.dart';
import 'package:app/services/sound_service.dart';
import 'package:app/widgets/backend_error_alert.dart';
import 'package:app/widgets/confetti_overlay.dart';
import 'package:app/widgets/dietary_settings_sheet.dart';
import 'package:app/widgets/history_sheet.dart';
import 'package:app/widgets/location_gate.dart';
import 'package:app/widgets/mode_selector.dart';
import 'package:app/widgets/ranked_list_view.dart';
import 'package:app/widgets/scan_filter_panel.dart';
import 'package:app/widgets/report_problem_modal.dart';
import 'package:app/widgets/spinning_wheel.dart';
import 'package:app/widgets/winner_modal.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final GlobalKey<SpinningWheelWidgetState> _wheelKey = GlobalKey<SpinningWheelWidgetState>();
  ShakeDetector? _shakeDetector;
  bool _isReportModalOpen = false;
  bool _showConfetti = false;

  @override
  void initState() {
    super.initState();
    _shakeDetector = ShakeDetector(onShake: _showReportModal);
    _shakeDetector?.startListening();
  }

  @override
  void dispose() {
    _shakeDetector?.stopListening();
    super.dispose();
  }

  void _showReportModal() async {
    if (_isReportModalOpen || !mounted) return;
    _isReportModalOpen = true;
    LogService.instance.info('UI', 'Opening technical problem report modal.');
    await ReportProblemModal.show(context);
    if (mounted) {
      _isReportModalOpen = false;
    }
  }

  void _showWinnerModal(WheelCandidate winner) async {
    final notifier = ref.read(wheelProvider.notifier);
    notifier.recordWinner(winner);
    final bookmarks = ref.read(wheelProvider).bookmarks;
    final isBookmarked = bookmarks.any((b) => b.id == winner.id);

    setState(() {
      _showConfetti = true;
    });

    String? action;
    String? bridgeMode;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => WinnerModal(
        winner: winner,
        isBookmarked: isBookmarked,
        onBookmark: () => notifier.toggleBookmark(winner),
        onRespin: () {
          action = 'respin';
        },
        onVetoAndRespin: () {
          action = 'veto';
        },
        onBridgeAction: (newMode) {
          action = 'bridge';
          bridgeMode = newMode;
        },
      ),
    );

    if (!mounted) return;

    if (action == 'respin') {
      _wheelKey.currentState?.spin();
    } else if (action == 'veto') {
      SoundService.instance.playPop();
      final vetoed = notifier.vetoCandidate(winner.id);
      if (!vetoed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('At least 2 options are required on the wheel.'),
            duration: Duration(seconds: 2),
          ),
        );
      } else {
        _wheelKey.currentState?.spin();
      }
    } else if (action == 'bridge') {
      if (winner.mode == 'cuisine' && bridgeMode == 'dish') {
        notifier.setMode('dish', cuisine: winner.title);
      } else if (winner.mode == 'dish' && bridgeMode == 'restaurant') {
        notifier.setMode('restaurant', dish: winner.title, dishCandidate: winner);
      } else if (bridgeMode != null) {
        notifier.setMode(bridgeMode!);
      }
    }
  }

  void _showSettings() {
    DietarySettingsSheet.show(context);
  }

  void _showHistory() {
    HistorySheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    final wheelState = ref.watch(wheelProvider);
    final notifier = ref.read(wheelProvider.notifier);

    ref.listen<WheelState>(wheelProvider, (previous, next) {
      if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage &&
          next.hasLocation) {
        BackendErrorAlert.show(
          context,
          message: next.errorMessage!,
          onRetry: () {
            notifier.dismissError();
            notifier.loadCandidates();
          },
        );
      }
    });

    if (!wheelState.hasLocation) {
      return LocationGate(
        failureReason: wheelState.locationFailureReason,
        isRequesting: wheelState.isRequestingLocation,
        onRequestLocation: notifier.refreshLocation,
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Row(
                        children: [
                          if (FeatureFlags.enableLocalHistory)
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF261C1C)
                                    : Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white12
                                      : const Color(0xFFF0E4DC),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withAlpha(
                                      Theme.of(context).brightness == Brightness.dark ? 30 : 8,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                icon: Icon(
                                  Icons.history_rounded,
                                  size: 21,
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? AppTheme.darkTextPrimary
                                      : AppTheme.textPrimary,
                                ),
                                tooltip: 'History',
                                onPressed: _showHistory,
                              ),
                            )
                          else
                            const SizedBox(width: 42),
                          Expanded(
                            child: Center(
                              child: !wheelState.isGoogleMapMode
                                  ? ModeSelector(
                                      activeMode: wheelState.spinMode,
                                      onModeChanged: notifier.setSpinMode,
                                    )
                                  : Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).brightness == Brightness.dark
                                            ? const Color(0xFF261C1C)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: Theme.of(context).brightness == Brightness.dark
                                              ? Colors.white12
                                              : const Color(0xFFF0E4DC),
                                          width: 1.0,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withAlpha(
                                              Theme.of(context).brightness == Brightness.dark ? 30 : 8,
                                            ),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.explore_rounded, size: 16, color: AppTheme.primary),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Google Places',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12.5,
                                              letterSpacing: -0.2,
                                              color: Theme.of(context).brightness == Brightness.dark
                                                  ? AppTheme.darkTextPrimary
                                                  : AppTheme.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                          ),
                          if (FeatureFlags.enableDietarySettings)
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF261C1C)
                                    : Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white12
                                      : const Color(0xFFF0E4DC),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withAlpha(
                                      Theme.of(context).brightness == Brightness.dark ? 30 : 8,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                icon: Icon(
                                  Icons.settings_outlined,
                                  size: 21,
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? AppTheme.darkTextPrimary
                                      : AppTheme.textPrimary,
                                ),
                                tooltip: 'Settings',
                                onPressed: _showSettings,
                              ),
                            )
                          else
                            const SizedBox(width: 42),
                        ],
                      ),
                    ),
            if (wheelState.spinMode != SpinMode.cuisine)
              ScanFilterPanel(
                radiusMiles: wheelState.radiusMiles,
              onRadiusChanged: notifier.setRadiusMiles,
              spinMode: wheelState.spinMode,
              dishPoolSize: wheelState.dishPoolSize,
              onDishPoolChanged: notifier.setDishPoolSize,
              cuisines: wheelState.availableCuisines,
              selectedCuisine: wheelState.selectedCuisine,
              onCuisineSelected: notifier.selectCuisine,
              selectedCuisines: wheelState.selectedCuisines,
              onCuisinesChanged: notifier.selectCuisines,
              isGoogleMode: wheelState.isGoogleMapMode,
              minRating: wheelState.minRating,
              onMinRatingChanged: notifier.setMinRating,
              minReviewCount: wheelState.minReviewCount,
              onMinReviewCountChanged: notifier.setMinReviewCount,
              restaurantPoolSize: wheelState.restaurantPoolSize,
              onRestaurantPoolSizeChanged: notifier.setRestaurantPoolSize,
              onRefreshLocation: notifier.refreshLocation,
            ),
            if ((wheelState.selectedCuisines.isNotEmpty && wheelState.spinMode != SpinMode.dish) ||
                wheelState.selectedDish != null ||
                wheelState.dietaryPreferences.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (wheelState.selectedCuisines.isNotEmpty && wheelState.spinMode != SpinMode.dish)
                        for (final cuisine in wheelState.selectedCuisines)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Chip(
                              avatar: const Text('🍜', style: TextStyle(fontSize: 12)),
                              label: Text(cuisine),
                              deleteIcon: const Icon(Icons.close, size: 16),
                              onDeleted: () => notifier.toggleCuisine(cuisine),
                            ),
                          ),
                      if (wheelState.selectedDish != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Chip(
                            avatar: const Text('🍲', style: TextStyle(fontSize: 12)),
                            label: Text(wheelState.selectedDish!),
                            deleteIcon: const Icon(Icons.close, size: 16),
                            onDeleted: () => notifier.setMode(wheelState.activeMode),
                          ),
                        ),
                      for (final dietKey in wheelState.dietaryPreferences)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Chip(
                            avatar: const Icon(Icons.eco, size: 14, color: Colors.green),
                            label: Text(
                              DietaryPreference.values
                                  .firstWhere((p) => p.key == dietKey, orElse: () => DietaryPreference.halal)
                                  .label,
                            ),
                            deleteIcon: const Icon(Icons.close, size: 16),
                            onDeleted: () => notifier.toggleDietary(dietKey),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Expanded(
              child: wheelState.isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
                  : wheelState.hasError && wheelState.candidates.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.wifi_off, size: 48, color: AppTheme.secondary),
                                const SizedBox(height: 12),
                                const Text(
                                  'Unable to load options',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  wheelState.errorMessage ?? 'Please check your connection and retry.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.primary,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  ),
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Retry'),
                                  onPressed: () => notifier.loadCandidates(),
                                ),
                              ],
                            ),
                          ),
                        )
                      : wheelState.candidates.isEmpty
                          ? Center(
                              child: SingleChildScrollView(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).brightness == Brightness.dark
                                          ? const Color(0xFF261C1C)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: Theme.of(context).brightness == Brightness.dark
                                            ? Colors.white12
                                            : const Color(0xFFFECACA),
                                        width: 1.0,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withAlpha(
                                            Theme.of(context).brightness == Brightness.dark ? 40 : 10,
                                          ),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primary.withAlpha(20),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.search_off_rounded,
                                            size: 32,
                                            color: AppTheme.primary,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          'No Places Found',
                                          style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                            color: Theme.of(context).brightness == Brightness.dark
                                                ? AppTheme.darkTextPrimary
                                                : AppTheme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          wheelState.isGoogleMapMode
                                              ? 'No restaurants match your minimum rating or distance thresholds.'
                                              : 'No options found matching your selected filters.',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: AppTheme.textMuted,
                                            fontSize: 12.5,
                                            height: 1.35,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppTheme.primary,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                            elevation: 2,
                                          ),
                                          icon: const Icon(Icons.restart_alt_rounded, size: 17),
                                          label: const Text('Reset Filters', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                          onPressed: () {
                                            SoundService.instance.playPop();
                                            notifier.resetFilters();
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            )
                      : wheelState.isListView &&
                              FeatureFlags.enableRankedListView &&
                              wheelState.spinMode != SpinMode.cuisine
                          ? RankedListView(
                              candidates: wheelState.candidates,
                              onCandidateSelected: _showWinnerModal,
                            )
                          : Center(
                              child: SingleChildScrollView(
                                physics: const ClampingScrollPhysics(),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SpinningWheelWidget(
                                      key: _wheelKey,
                                      candidates: wheelState.candidates,
                                      isSpinning: wheelState.isSpinning,
                                      latitude: wheelState.latitude,
                                      longitude: wheelState.longitude,
                                      locationName: wheelState.locationName,
                                      onLocationTap: notifier.refreshLocation,
                                      onSpinTriggered: () => notifier.setSpinning(true),
                                      onWinnerSelected: (winner) {
                                        notifier.setSpinning(false);
                                        _showWinnerModal(winner);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
            ),
            if (FeatureFlags.enableRankedListView &&
                wheelState.spinMode != SpinMode.cuisine)
              Padding(
                padding: const EdgeInsets.only(bottom: 24, top: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FloatingActionButton.extended(
                      heroTag: 'renew_mode',
                      backgroundColor: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF2A1E1E)
                          : Colors.white,
                      foregroundColor: Theme.of(context).brightness == Brightness.dark
                          ? AppTheme.darkTextPrimary
                          : AppTheme.textPrimary,
                      elevation: 3,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white12
                              : const Color(0xFFF0E4DC),
                          width: 1.2,
                        ),
                      ),
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: AppTheme.primary,
                      ),
                      label: const Text(
                        'Renew',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      onPressed: wheelState.isSpinning
                          ? null
                          : () {
                              SoundService.instance.playPop();
                              notifier.refreshCurrentMode();
                            },
                    ),
                    const SizedBox(width: 12),
                    FloatingActionButton.extended(
                      heroTag: 'view_toggle',
                      backgroundColor: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF2A1E1E)
                          : Colors.white,
                      foregroundColor: Theme.of(context).brightness == Brightness.dark
                          ? AppTheme.darkTextPrimary
                          : AppTheme.textPrimary,
                      elevation: 3,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white12
                              : const Color(0xFFF0E4DC),
                          width: 1.2,
                        ),
                      ),
                      icon: Icon(
                        wheelState.isListView ? Icons.pie_chart_rounded : Icons.format_list_bulleted_rounded,
                        color: AppTheme.primary,
                      ),
                      label: Text(
                        wheelState.isListView ? 'Show Wheel' : 'Show Ranked List',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      onPressed: wheelState.isSpinning ? null : notifier.toggleListView,
                    ),
                  ],
                ),
              ),
                  ],
                ),
              ),
            ),
            ConfettiOverlay(
              trigger: _showConfetti,
              onFinished: () {
                if (mounted) {
                  setState(() {
                    _showConfetti = false;
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

