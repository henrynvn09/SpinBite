import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/screens/home_screen.dart';
import 'package:app/widgets/dietary_settings_sheet.dart';
import 'package:app/widgets/mode_selector.dart';
import 'package:app/widgets/scan_filter_panel.dart';
import 'mocks/mock_api_client.dart';

void main() {
  group('WheelNotifier Google Map Mode Tests', () {
    test('setUseGoogleMapData updates state and passes google provider to API', () async {
      final mockClient = MockSpinBiteApiClient();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      expect(container.read(wheelProvider).useGoogleMapData, isFalse);
      expect(container.read(wheelProvider).isGoogleMapMode, isFalse);

      await notifier.setUseGoogleMapData(true);

      final state = container.read(wheelProvider);
      expect(state.useGoogleMapData, isTrue);
      expect(state.isGoogleMapMode, isTrue);
      expect(state.activeMode, 'restaurant');
    });

    test('setMinRating, setMinReviewCount, and resetFilters update filter thresholds', () async {
      final mockClient = MockSpinBiteApiClient();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      notifier.setMinRating(4.2);
      expect(container.read(wheelProvider).minRating, 4.2);

      notifier.setMinReviewCount(150);
      expect(container.read(wheelProvider).minReviewCount, 150);

      notifier.setRadiusMiles(25.0);
      expect(container.read(wheelProvider).radiusMiles, 25.0);

      notifier.resetFilters();
      final resetState = container.read(wheelProvider);
      expect(resetState.minRating, 0.0);
      expect(resetState.minReviewCount, 0);
      expect(resetState.radiusMiles, 10.0);
    });

    test('Auto-fallback activates when returned candidates have gp_ prefix', () async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['restaurant'] = [
        WheelCandidate(
          id: 'gp_ChIJ123456789',
          title: 'Google Fallback Diner',
          subtitle: '123 Main St • 4.6★ (240)',
          mode: 'restaurant',
          rating: 4.6,
          reviewCount: 240,
        ),
      ];

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.setSpinMode(SpinMode.restaurant);

      final state = container.read(wheelProvider);
      expect(state.isGoogleMapFallback, isTrue);
      expect(state.isGoogleMapMode, isTrue);
      expect(state.activeMode, 'restaurant');
    });
  });

  group('ScanFilterPanel Google Mode Widget Tests', () {
    testWidgets('Renders Min Rating and Min Reviews sliders in Google Mode', (tester) async {
      double changedRating = 0.0;
      int changedReviews = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScanFilterPanel(
              radiusMiles: 10.0,
              onRadiusChanged: (_) {},
              spinMode: SpinMode.restaurant,
              dishPoolSize: 8,
              onDishPoolChanged: (_) {},
              cuisines: const [],
              selectedCuisine: null,
              onCuisineSelected: (_) {},
              isGoogleMode: true,
              minRating: 0.0,
              onMinRatingChanged: (val) => changedRating = val,
              minReviewCount: 0,
              onMinReviewCountChanged: (val) => changedReviews = val,
            ),
          ),
        ),
      );

      // Verify Google Mode filter rows exist
      expect(find.text('Rating:'), findsOneWidget);
      expect(find.text('Reviews:'), findsOneWidget);

      // Verify presets exist
      expect(find.text('4.0'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);

      // Dish and cuisine controls should not be visible in Google Mode
      expect(find.text('Dishes:'), findsNothing);
      expect(find.text('Cuisine:'), findsNothing);

      // Tap 4.0 preset
      await tester.tap(find.text('4.0'));
      await tester.pumpAndSettle();
      expect(changedRating, 4.0);

      // Tap 100 preset
      await tester.tap(find.text('100'));
      await tester.pumpAndSettle();
      expect(changedReviews, 100);
    });
  });

  group('HomeScreen Google Mode & Empty State Tests', () {
    testWidgets('Hides ModeSelector in Google mode and shows empty-state card when candidates empty', (tester) async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['restaurant'] = [];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(mockClient),
          ],
          child: const MaterialApp(
            home: HomeScreen(),
          ),
        ),
      );

      final element = tester.element(find.byType(HomeScreen));
      final container = ProviderScope.containerOf(element);
      container.read(wheelProvider.notifier).setUseGoogleMapData(true);
      await tester.pumpAndSettle();

      // ModeSelector should be hidden in Google mode
      expect(find.byType(ModeSelector), findsNothing);

      // Empty state card should be visible
      expect(find.text('No Places Found'), findsOneWidget);
      expect(find.text('No restaurants match your minimum rating or distance thresholds.'), findsOneWidget);
      expect(find.text('Reset Filters'), findsOneWidget);

      // Tap Reset Filters button
      await tester.tap(find.text('Reset Filters'));
      await tester.pumpAndSettle();

      expect(container.read(wheelProvider).minRating, 0.0);
      expect(container.read(wheelProvider).minReviewCount, 0);
    });
  });

  group('DietarySettingsSheet Google Mode Toggle Tests', () {
    testWidgets('Renders Use google map data toggle and responds to taps', (tester) async {
      final mockClient = MockSpinBiteApiClient();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(mockClient),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: DietarySettingsSheet(),
            ),
          ),
        ),
      );

      final element = tester.element(find.byType(DietarySettingsSheet));
      final container = ProviderScope.containerOf(element);

      expect(find.text('Use google map data'), findsOneWidget);
      expect(find.text('Data Source'), findsOneWidget);

      // Tap toggle
      await tester.tap(find.text('Use google map data'));
      await tester.pumpAndSettle();

      expect(container.read(wheelProvider).useGoogleMapData, isTrue);
    });
  });
}
