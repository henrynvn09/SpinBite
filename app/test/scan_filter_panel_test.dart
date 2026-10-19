import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/widgets/scan_filter_panel.dart';

void main() {
  group('ScanFilterPanel Widget Tests', () {
    testWidgets('Restaurant mode renders only radius controls', (tester) async {
      double changedRadius = 10.0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScanFilterPanel(
              radiusMiles: 10.0,
              onRadiusChanged: (val) => changedRadius = val,
              spinMode: SpinMode.restaurant,
              dishPoolSize: 8,
              onDishPoolChanged: (_) {},
              cuisines: const ['Mexican', 'Italian'],
              selectedCuisine: null,
              onCuisineSelected: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Radius:'), findsOneWidget);
      expect(find.text('10 mi'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('25'), findsOneWidget);

      // Dish and cuisine controls should not be visible
      expect(find.text('Dishes:'), findsNothing);
      expect(find.text('Cuisine:'), findsNothing);

      // Tap 25 preset
      await tester.tap(find.text('25'));
      await tester.pumpAndSettle();
      expect(changedRadius, 25.0);
    });

    testWidgets('Dish mode renders unified Bento panel with radius, dish pool, and cuisine button', (tester) async {
      double changedRadius = 10.0;
      int changedPool = 8;
      String? changedCuisine;
      Set<String>? changedCuisines;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScanFilterPanel(
              radiusMiles: 10.0,
              onRadiusChanged: (val) => changedRadius = val,
              spinMode: SpinMode.dish,
              dishPoolSize: 8,
              onDishPoolChanged: (val) => changedPool = val,
              cuisines: const ['Mexican', 'Italian', 'Asian'],
              selectedCuisine: null,
              onCuisineSelected: (val) => changedCuisine = val,
              onCuisinesChanged: (val) => changedCuisines = val,
            ),
          ),
        ),
      );

      // All 3 sections unified in one panel
      expect(find.text('Radius:'), findsOneWidget);
      expect(find.text('Dishes:'), findsOneWidget);
      expect(find.text('Cuisine:'), findsOneWidget);
      expect(find.text('All Cuisines'), findsOneWidget);

      // Tap 50 dishes preset
      await tester.tap(find.text('50'));
      await tester.pumpAndSettle();
      expect(changedPool, 50);

      // Tap 15 mi radius preset
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      expect(changedRadius, 15.0);

      // Tap Cuisine button to open modal sheet
      await tester.tap(find.text('All Cuisines'));
      await tester.pumpAndSettle();

      // Modal bottom sheet should now be visible
      expect(find.text('Filter Cuisines'), findsOneWidget);
      expect(find.text('Mexican'), findsOneWidget);
      expect(find.text('Italian'), findsOneWidget);
      expect(find.text('Asian'), findsOneWidget);

      // Select Mexican cuisine
      await tester.tap(find.text('Mexican'));
      await tester.pumpAndSettle();

      // Tap Apply
      await tester.tap(find.text('Apply (1)'));
      await tester.pumpAndSettle();

      expect(changedCuisine, 'Mexican');
      expect(changedCuisines, {'Mexican'});
    });

    testWidgets('Shows Clear button when cuisine is selected', (tester) async {
      String? changedCuisine = 'Italian';
      Set<String>? changedCuisines = {'Italian'};

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScanFilterPanel(
              radiusMiles: 10.0,
              onRadiusChanged: (_) {},
              spinMode: SpinMode.dish,
              dishPoolSize: 8,
              onDishPoolChanged: (_) {},
              cuisines: const ['Mexican', 'Italian'],
              selectedCuisine: 'Italian',
              onCuisineSelected: (val) => changedCuisine = val,
              selectedCuisines: const {'Italian'},
              onCuisinesChanged: (val) => changedCuisines = val,
            ),
          ),
        ),
      );

      expect(find.text('Clear'), findsOneWidget);
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(changedCuisine, isNull);
      expect(changedCuisines, isEmpty);
    });

    testWidgets('Allows multi-choice cuisine selection in modal popup', (tester) async {
      Set<String>? selectedCuisines;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScanFilterPanel(
              radiusMiles: 10.0,
              onRadiusChanged: (_) {},
              spinMode: SpinMode.dish,
              dishPoolSize: 8,
              onDishPoolChanged: (_) {},
              cuisines: const ['Mexican', 'Italian', 'Asian'],
              selectedCuisine: null,
              onCuisineSelected: (_) {},
              onCuisinesChanged: (val) => selectedCuisines = val,
            ),
          ),
        ),
      );

      // Open modal
      await tester.tap(find.text('All Cuisines'));
      await tester.pumpAndSettle();

      // Tap Mexican and Italian
      await tester.tap(find.text('Mexican'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Italian'));
      await tester.pumpAndSettle();

      // Apply
      await tester.tap(find.text('Apply (2)'));
      await tester.pumpAndSettle();

      expect(selectedCuisines, {'Mexican', 'Italian'});
    });

    testWidgets('Cuisine mode renders nothing (SizedBox.shrink)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScanFilterPanel(
              radiusMiles: 10.0,
              onRadiusChanged: (_) {},
              spinMode: SpinMode.cuisine,
              dishPoolSize: 8,
              onDishPoolChanged: (_) {},
              cuisines: const ['Mexican', 'Italian'],
              selectedCuisine: null,
              onCuisineSelected: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Radius:'), findsNothing);
      expect(find.text('Dishes:'), findsNothing);
      expect(find.text('Cuisine:'), findsNothing);
      expect(find.byType(Slider), findsNothing);
    });

    testWidgets('Tapping GPS button triggers onRefreshLocation callback', (tester) async {
      bool gpsTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScanFilterPanel(
              radiusMiles: 10.0,
              onRadiusChanged: (_) {},
              spinMode: SpinMode.restaurant,
              dishPoolSize: 8,
              onDishPoolChanged: (_) {},
              cuisines: const ['Mexican'],
              selectedCuisine: null,
              onCuisineSelected: (_) {},
              onRefreshLocation: () => gpsTapped = true,
            ),
          ),
        ),
      );

      expect(find.text('GPS'), findsOneWidget);
      await tester.tap(find.text('GPS'));
      await tester.pumpAndSettle();

      expect(gpsTapped, isTrue);
    });
  });
}
