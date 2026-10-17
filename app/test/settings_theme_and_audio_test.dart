import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/providers/theme_provider.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/widgets/audio_settings_sheet.dart';
import 'package:app/widgets/dietary_settings_sheet.dart';
import 'mocks/mock_api_client.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ThemeProvider Unit Tests', () {
    test('Defaults to ThemeMode.system and updates state on setThemeMode', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(themeModeProvider), ThemeMode.system);

      await container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);
      expect(container.read(themeModeProvider), ThemeMode.dark);

      await container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.light);
      expect(container.read(themeModeProvider), ThemeMode.light);
    });
  });

  group('DietarySettingsSheet Theme & Audio Widget Tests', () {
    testWidgets('Renders Theme segmented pills and allows switching theme', (tester) async {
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

      await tester.pumpAndSettle();

      // Verify Theme title and 3 segmented pills
      expect(find.text('Theme'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('System'), findsOneWidget);

      // Tap Dark theme pill
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      // Tap Light theme pill
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
    });

    testWidgets('Audio Effects subsection tile opens AudioSettingsSheet', (tester) async {
      final mockClient = MockSpinBiteApiClient();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(mockClient),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => DietarySettingsSheet.show(ctx),
                    child: const Text('Open Settings'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Open settings sheet
      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();

      // Verify Audio Effects tile is present
      final audioTile = find.text('Audio Effects');
      expect(audioTile, findsOneWidget);

      // Tap Audio Effects tile to open sub-sheet
      await tester.ensureVisible(audioTile);
      await tester.tap(audioTile);
      await tester.pumpAndSettle();

      // Verify AudioSettingsSheet is displayed
      expect(find.byType(AudioSettingsSheet), findsOneWidget);
      expect(find.text('Sound Effects'), findsOneWidget);
      expect(find.text('Wheel Ticks & Settle'), findsOneWidget);
      expect(find.text('Spin Launch & Windup'), findsOneWidget);
      expect(find.text('Winner Fanfare'), findsOneWidget);
      expect(find.text('Button Clicks & Pops'), findsOneWidget);

      // Test back button closes AudioSettingsSheet
      final backButton = find.byTooltip('Back');
      expect(backButton, findsOneWidget);
      await tester.tap(backButton);
      await tester.pumpAndSettle();

      // Verify returned to DietarySettingsSheet
      expect(find.byType(AudioSettingsSheet), findsNothing);
      expect(find.byType(DietarySettingsSheet), findsOneWidget);
    });
  });
}
