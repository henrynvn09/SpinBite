import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/main.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/widgets/spinning_wheel.dart';
import 'package:app/widgets/winner_modal.dart';
import '../test/mocks/mock_api_client.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('End-to-End Spin Flow: Mode selection -> Spin -> Winner celebration', (WidgetTester tester) async {
    final mockClient = MockSpinBiteApiClient();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
        child: const SpinBiteApp(),
      ),
    );

    await tester.pumpAndSettle();

    // 1. Verify Home renders with Cuisine mode
    expect(find.text('SpinBite'), findsOneWidget);
    expect(find.text('🍜 Cuisine'), findsOneWidget);
    expect(find.byType(SpinningWheelWidget), findsOneWidget);

    // 2. Switch mode to Dish
    await tester.tap(find.text('🍲 Dish'));
    await tester.pumpAndSettle();
    expect(find.text('🍲 Dish'), findsOneWidget);

    // 3. Switch mode to Restaurant
    await tester.tap(find.text('🏪 Restaurant'));
    await tester.pumpAndSettle();
    expect(find.text('🏪 Restaurant'), findsOneWidget);

    // 4. Tap Center Spin Button
    await tester.tap(find.text('SPIN!'));
    await tester.pump(); // Start animation
    await tester.pump(const Duration(milliseconds: 4000)); // Complete deceleration
    await tester.pumpAndSettle();

    // 5. Verify Winner Modal opens
    expect(find.byType(WinnerModal), findsOneWidget);
    expect(find.text('We Have a Winner!'), findsOneWidget);
  });
}
