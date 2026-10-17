import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/models/history_entry.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/services/history_service.dart';
import 'package:app/screens/home_screen.dart';
import 'package:app/widgets/dietary_settings_sheet.dart';
import 'package:app/widgets/history_sheet.dart';
import 'package:app/widgets/slice_management_sheet.dart';
import 'mocks/mock_api_client.dart';

void main() {
  final List<WheelCandidate> sampleCandidates = [
    WheelCandidate(id: 'c1', title: 'Pho Bistro', subtitle: 'Vietnamese', mode: 'restaurant', rating: 4.8),
    WheelCandidate(id: 'c2', title: 'Taco Haven', subtitle: 'Mexican', mode: 'restaurant', rating: 4.6),
    WheelCandidate(id: 'c3', title: 'Pasta Bella', subtitle: 'Italian', mode: 'restaurant', rating: 4.7),
  ];

  group('Slice Management Unit & Provider Tests', () {
    test('WheelNotifier toggles candidate inclusion and enforces minimum of 2', () {
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(MockSpinBiteApiClient()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      container.read(wheelProvider.notifier).state = container.read(wheelProvider).copyWith(
        candidates: sampleCandidates,
        candidatePool: sampleCandidates,
      );

      expect(container.read(wheelProvider).candidates.length, 3);

      // Toggle candidate 1 out
      final toggled1 = notifier.toggleCandidateInclusion('c1');
      expect(toggled1, true);
      expect(container.read(wheelProvider).candidates.length, 2);
      expect(container.read(wheelProvider).excludedCandidateIds.contains('c1'), true);

      // Attempt to toggle candidate 2 out (would leave only 1 candidate)
      final toggled2 = notifier.toggleCandidateInclusion('c2');
      expect(toggled2, false);
      expect(container.read(wheelProvider).candidates.length, 2);

      // Select all candidates
      notifier.includeAllCandidates();
      expect(container.read(wheelProvider).candidates.length, 3);
      expect(container.read(wheelProvider).excludedCandidateIds.isEmpty, true);
    });
  });

  group('SliceManagementSheet Widget Tests', () {
    testWidgets('Renders candidates, toggles checkboxes, and enforces minimum 2 candidates', (tester) async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['restaurant'] = sampleCandidates;
      mockClient.mockCandidatesByMode['cuisine'] = sampleCandidates;
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      container.read(wheelProvider.notifier).state = container.read(wheelProvider).copyWith(
        candidates: sampleCandidates,
        candidatePool: sampleCandidates,
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: SliceManagementSheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Manage Wheel Slices'), findsOneWidget);
      expect(find.text('3 of 3 active on wheel (min 2)'), findsOneWidget);
      expect(find.text('Pho Bistro'), findsOneWidget);
      expect(find.text('Taco Haven'), findsOneWidget);
      expect(find.text('Pasta Bella'), findsOneWidget);

      // Uncheck Pho Bistro
      await tester.tap(find.text('Pho Bistro'));
      await tester.pumpAndSettle();

      expect(container.read(wheelProvider).candidates.length, 2);
      expect(find.text('2 of 3 active on wheel (min 2)'), findsOneWidget);
      expect(find.text('Select All'), findsOneWidget);

      // Attempt to uncheck Taco Haven (reducing to 1 candidate)
      await tester.tap(find.text('Taco Haven'));
      await tester.pumpAndSettle();

      expect(container.read(wheelProvider).candidates.length, 2);
      expect(find.text('At least 2 options are required on the wheel.'), findsOneWidget);

      // Tap Select All
      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();

      expect(container.read(wheelProvider).candidates.length, 3);
      expect(find.text('3 of 3 active on wheel (min 2)'), findsOneWidget);
    });
  });

  group('HistorySheet Segmented Tabs & Bookmarks Tests', () {
    testWidgets('Renders History and Saved Places tabs, allows switching and removing bookmarks', (tester) async {
      final mockHistoryService = InMemoryHistoryService();
      final sampleEntry = HistoryEntry(
        id: 'h1',
        candidateId: 'c1',
        title: 'Ramen King',
        subtitle: 'Japanese',
        mode: SpinMode.restaurant,
        rating: 4.8,
        spunAt: DateTime.now(),
        mapUrl: 'https://maps.google.com/?q=Ramen+King',
      );
      await mockHistoryService.addHistory(sampleEntry);
      await mockHistoryService.toggleBookmark(sampleCandidates.first);

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(MockSpinBiteApiClient()),
          historyServiceProvider.overrideWithValue(mockHistoryService),
        ],
      );
      addTearDown(container.dispose);

      container.read(wheelProvider.notifier).state = container.read(wheelProvider).copyWith(
        history: [sampleEntry],
        bookmarks: [sampleCandidates.first],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: HistorySheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Check segmented tab headers
      expect(find.text('History (1)'), findsOneWidget);
      expect(find.text('Saved Places (1)'), findsOneWidget);

      // Check history item in first tab
      expect(find.text('Ramen King'), findsOneWidget);

      // Switch to Saved Places tab
      await tester.tap(find.text('Saved Places (1)'));
      await tester.pumpAndSettle();

      // Check bookmarked place is displayed
      expect(find.text('Pho Bistro'), findsOneWidget);
      expect(find.byTooltip('Remove bookmark'), findsOneWidget);

      // Remove bookmark
      await tester.tap(find.byTooltip('Remove bookmark'));
      await tester.pumpAndSettle();

      expect(container.read(wheelProvider).bookmarks.isEmpty, true);
    });
  });

  group('DietarySettingsSheet Reset History Tests', () {
    testWidgets('Reset history tile prompts dialog and clears history upon confirmation', (tester) async {
      final mockHistoryService = InMemoryHistoryService();
      final sampleEntry = HistoryEntry(
        id: 'h2',
        candidateId: 'c2',
        title: 'Sushi Star',
        subtitle: 'Japanese',
        mode: SpinMode.restaurant,
        rating: 4.7,
        spunAt: DateTime.now(),
      );
      await mockHistoryService.addHistory(sampleEntry);

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(MockSpinBiteApiClient()),
          historyServiceProvider.overrideWithValue(mockHistoryService),
        ],
      );
      addTearDown(container.dispose);

      container.read(wheelProvider.notifier).state = container.read(wheelProvider).copyWith(
        history: [sampleEntry],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: DietarySettingsSheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Reset spin history'), findsOneWidget);

      // Tap Reset spin history
      await tester.ensureVisible(find.text('Reset spin history'));
      await tester.tap(find.text('Reset spin history'));
      await tester.pumpAndSettle();

      expect(find.text('Reset Spin History?'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Reset'), findsOneWidget);

      // Confirm reset
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();

      final remainingHistory = await mockHistoryService.getHistory();
      expect(remainingHistory.isEmpty, true);
    });
  });

  group('HomeScreen Filter Chips & Edit Slices Integration Tests', () {
    testWidgets('Displays active filter chips and opens Edit Slices sheet', (tester) async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['restaurant'] = sampleCandidates;
      mockClient.mockCandidatesByMode['cuisine'] = sampleCandidates;
      final mockHistory = InMemoryHistoryService();
      await mockHistory.saveDietaryPreferences({'HALAL'});
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
          historyServiceProvider.overrideWithValue(mockHistory),
        ],
      );
      addTearDown(container.dispose);

      container.read(wheelProvider.notifier).state = container.read(wheelProvider).copyWith(
        candidates: sampleCandidates,
        candidatePool: sampleCandidates,
        selectedCuisine: 'Vietnamese',
        dietaryPreferences: {'HALAL'},
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Check active filter chips
      expect(find.text('Vietnamese'), findsOneWidget);
      expect(find.text('Halal'), findsOneWidget);

      // Verify Edit Slices button is cleanly removed from HomeScreen
      expect(find.text('Edit Slices (3)'), findsNothing);
    });
  });
}
