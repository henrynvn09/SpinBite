import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/config/feature_flags.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/services/api_client.dart';
import 'package:app/theme/app_theme.dart';
import 'package:app/widgets/spinning_wheel.dart';
import 'package:app/widgets/winner_modal.dart';

final apiClientProvider = Provider<SpinBiteApiClient>((ref) {
  return HttpSpinBiteApiClient();
});

class WheelState {
  final String activeMode; // cuisine, dish, restaurant
  final String? selectedCuisine;
  final List<WheelCandidate> candidates;
  final bool isLoading;
  final bool isSpinning;
  final bool isListView;
  final Set<String> dietaryPreferences;

  WheelState({
    this.activeMode = 'restaurant',
    this.selectedCuisine,
    this.candidates = const [],
    this.isLoading = false,
    this.isSpinning = false,
    this.isListView = false,
    this.dietaryPreferences = const {},
  });

  WheelState copyWith({
    String? activeMode,
    String? selectedCuisine,
    List<WheelCandidate>? candidates,
    bool? isLoading,
    bool? isSpinning,
    bool? isListView,
    Set<String>? dietaryPreferences,
  }) {
    return WheelState(
      activeMode: activeMode ?? this.activeMode,
      selectedCuisine: selectedCuisine ?? this.selectedCuisine,
      candidates: candidates ?? this.candidates,
      isLoading: isLoading ?? this.isLoading,
      isSpinning: isSpinning ?? this.isSpinning,
      isListView: isListView ?? this.isListView,
      dietaryPreferences: dietaryPreferences ?? this.dietaryPreferences,
    );
  }
}

class WheelNotifier extends Notifier<WheelState> {
  SpinBiteApiClient get _client => ref.read(apiClientProvider);

  @override
  WheelState build() {
    final initialMode = FeatureFlags.cuisineMode == CuisineMode.disabled ? 'restaurant' : 'cuisine';
    // Load candidates asynchronously after initial build
    Future.microtask(() => loadCandidates());
    return WheelState(activeMode: initialMode);
  }

  Future<void> setMode(String mode) async {
    if (state.activeMode == mode) return;
    state = state.copyWith(activeMode: mode);
    await loadCandidates();
  }

  void toggleListView() {
    state = state.copyWith(isListView: !state.isListView);
  }

  void toggleDietary(String flag) {
    final updated = Set<String>.from(state.dietaryPreferences);
    if (updated.contains(flag)) {
      updated.remove(flag);
    } else {
      updated.add(flag);
    }
    state = state.copyWith(dietaryPreferences: updated);
    loadCandidates();
  }

  Future<void> loadCandidates() async {
    state = state.copyWith(isLoading: true);
    try {
      final candidates = await _client.getWheelCandidates(
        mode: state.activeMode,
        cuisine: state.selectedCuisine,
        dietary: state.dietaryPreferences.toList(),
        count: 8,
      );
      state = state.copyWith(candidates: candidates, isLoading: false);
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  void setSpinning(bool spinning) {
    state = state.copyWith(isSpinning: spinning);
  }

  void vetoCandidate(String candidateId) {
    final remaining = state.candidates.where((c) => c.id != candidateId).toList();
    state = state.copyWith(candidates: remaining);
  }
}

final wheelProvider = NotifierProvider<WheelNotifier, WheelState>(WheelNotifier.new);

void main() {
  runApp(const ProviderScope(child: SpinBiteApp()));
}

class SpinBiteApp extends StatelessWidget {
  const SpinBiteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpinBite',
      theme: AppTheme.lightTheme,
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _showWinnerModal(BuildContext context, WidgetRef ref, WheelCandidate winner) {
    final notifier = ref.read(wheelProvider.notifier);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => WinnerModal(
        winner: winner,
        onRespin: () {
          // Trigger spin
        },
        onVetoAndRespin: () {
          notifier.vetoCandidate(winner.id);
        },
        onBridgeAction: (newMode) {
          notifier.setMode(newMode);
        },
      ),
    );
  }

  void _showSettings(BuildContext context, WidgetRef ref) {
    final state = ref.watch(wheelProvider);
    final notifier = ref.read(wheelProvider.notifier);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dietary Preferences',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Halal'),
              value: state.dietaryPreferences.contains('HALAL'),
              activeThumbColor: AppTheme.primary,
              onChanged: (_) => notifier.toggleDietary('HALAL'),
            ),
            SwitchListTile(
              title: const Text('Vegetarian'),
              value: state.dietaryPreferences.contains('VEGETARIAN'),
              activeThumbColor: AppTheme.primary,
              onChanged: (_) => notifier.toggleDietary('VEGETARIAN'),
            ),
            SwitchListTile(
              title: const Text('Vegan'),
              value: state.dietaryPreferences.contains('VEGAN'),
              activeThumbColor: AppTheme.primary,
              onChanged: (_) => notifier.toggleDietary('VEGAN'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wheelState = ref.watch(wheelProvider);
    final notifier = ref.read(wheelProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('🎡 ', style: TextStyle(fontSize: 24)),
            Text('SpinBite'),
          ],
        ),
        actions: [
          if (FeatureFlags.enableDietarySettings)
            IconButton(
              icon: const Icon(Icons.settings, color: AppTheme.textPrimary),
              onPressed: () => _showSettings(context, ref),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),
            // Mode Selector Pills
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (FeatureFlags.cuisineMode != CuisineMode.disabled) ...[
                    _buildModePill(
                      label: '🍜 Cuisine',
                      mode: 'cuisine',
                      active: wheelState.activeMode == 'cuisine',
                      onTap: () => notifier.setMode('cuisine'),
                    ),
                    const SizedBox(width: 8),
                  ],
                  _buildModePill(
                    label: '🍲 Dish',
                    mode: 'dish',
                    active: wheelState.activeMode == 'dish',
                    onTap: () => notifier.setMode('dish'),
                  ),
                  const SizedBox(width: 8),
                  _buildModePill(
                    label: '🏪 Restaurant',
                    mode: 'restaurant',
                    active: wheelState.activeMode == 'restaurant',
                    onTap: () => notifier.setMode('restaurant'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Content Area: Wheel or Ranked List
            Expanded(
              child: wheelState.isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
                  : wheelState.isListView && FeatureFlags.enableRankedListView
                      ? _buildRankedList(wheelState.candidates)
                      : Center(
                          child: SpinningWheelWidget(
                            candidates: wheelState.candidates,
                            isSpinning: wheelState.isSpinning,
                            onSpinTriggered: () => notifier.setSpinning(true),
                            onWinnerSelected: (winner) {
                              notifier.setSpinning(false);
                              _showWinnerModal(context, ref, winner);
                            },
                          ),
                        ),
            ),

            // Bottom Floating View Toggle (Wheel vs List)
            if (FeatureFlags.enableRankedListView)
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: FloatingActionButton.extended(
                  heroTag: 'view_toggle',
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.textPrimary,
                  elevation: 3,
                  icon: Icon(wheelState.isListView ? Icons.pie_chart : Icons.format_list_bulleted),
                  label: Text(wheelState.isListView ? 'Show Wheel' : 'Show Ranked List'),
                  onPressed: () => notifier.toggleListView(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildModePill({
    required String label,
    required String mode,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppTheme.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? AppTheme.primary : AppTheme.border,
            width: 1.5,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withAlpha(60),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : AppTheme.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildRankedList(List<WheelCandidate> candidates) {
    if (candidates.isEmpty) {
      return const Center(child: Text('No places found'));
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: candidates.length,
      itemBuilder: (context, index) {
        final c = candidates[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 1,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AppTheme.background,
              child: Text('#${index + 1}', style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold)),
            ),
            title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(c.subtitle),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star, color: Colors.amber, size: 18),
                const SizedBox(width: 4),
                Text(c.rating.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        );
      },
    );
  }
}
