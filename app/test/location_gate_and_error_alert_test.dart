import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/screens/home_screen.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/location_service.dart';
import 'package:app/widgets/backend_error_alert.dart';
import 'package:app/widgets/location_gate.dart';
import 'package:app/widgets/spinning_wheel.dart';

class MockErrorApiClient implements SpinBiteApiClient {
  bool shouldFail = false;
  String errorMessage = '500 Internal Server Error';

  @override
  Future<List<String>> getCuisines() async => ['Mexican', 'Italian', 'Japanese'];

  @override
  Future<Map<String, dynamic>> getConfig() async => {};

  @override
  Future<List<WheelCandidate>> getWheelCandidates({
    required String mode,
    String? cuisine,
    String? dish,
    List<String>? dietary,
    required double lat,
    required double lng,
    double radius = 15000,
    int count = 8,
    String? provider,
    double? minRating,
    int? minReviews,
  }) async {
    if (shouldFail) {
      throw Exception(errorMessage);
    }
    return [
      WheelCandidate(id: '1', title: 'Tacos', subtitle: 'Taqueria', mode: 'dish', rating: 4.6),
      WheelCandidate(id: '2', title: 'Ramen', subtitle: 'Noodle Bar', mode: 'dish', rating: 4.8),
    ];
  }

  @override
  Future<Map<String, dynamic>> sendTelemetry(Map<String, dynamic> reportPayload) async => {'status': 'ok'};

  @override
  Future<String?> reverseGeocode({required double lat, required double lng}) async => 'Garland, TX';
}

void main() {
  setUp(() {
    LocationService.testLocationOverride = const UserLocation(latitude: 32.7767, longitude: -96.7970);
    LocationService.testFailureOverride = null;
  });

  group('LocationGate Widget Unit Tests', () {
    testWidgets('Renders radar visual, title, and initial action button', (tester) async {
      bool requested = false;
      await tester.pumpWidget(
        MaterialApp(
          home: LocationGate(
            failureReason: null,
            isRequesting: false,
            onRequestLocation: () {
              requested = true;
            },
          ),
        ),
      );

      expect(find.text('Location Access Required'), findsOneWidget);
      expect(find.byIcon(Icons.near_me_rounded), findsWidgets);
      expect(find.text('Allow Location Access'), findsOneWidget);

      await tester.tap(find.text('Allow Location Access'));
      expect(requested, isTrue);
    });

    testWidgets('Shows CircularProgressIndicator when isRequesting is true', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: LocationGate(
            failureReason: null,
            isRequesting: true,
            onRequestLocation: () {},
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Allow Location Access'), findsNothing);
    });

    testWidgets('Displays permanent denial instructions when permissionDeniedForever', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: LocationGate(
            failureReason: LocationFailureReason.permissionDeniedForever,
            isRequesting: false,
            onRequestLocation: () {},
          ),
        ),
      );

      expect(find.text('Location Permission Blocked'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    });

    testWidgets('Displays GPS service disabled notice when serviceDisabled', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: LocationGate(
            failureReason: LocationFailureReason.serviceDisabled,
            isRequesting: false,
            onRequestLocation: () {},
          ),
        ),
      );

      expect(find.textContaining('Device GPS is turned off'), findsOneWidget);
      expect(find.byIcon(Icons.location_off_rounded), findsOneWidget);
    });

    testWidgets('Displays timeout notice when timeoutOrError', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: LocationGate(
            failureReason: LocationFailureReason.timeoutOrError,
            isRequesting: false,
            onRequestLocation: () {},
          ),
        ),
      );

      expect(find.textContaining('GPS lookup timed out'), findsOneWidget);
    });
  });

  group('BackendErrorAlert Widget Unit Tests', () {
    testWidgets('Renders dialog with error message and handles retry and dismiss', (tester) async {
      bool retried = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  BackendErrorAlert.show(
                    ctx,
                    message: 'Network connection reset by peer',
                    onRetry: () {
                      retried = true;
                    },
                  );
                },
                child: const Text('Trigger Alert'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Alert'));
      await tester.pumpAndSettle();

      expect(find.text('Backend Error'), findsOneWidget);
      expect(find.text('Network connection reset by peer'), findsOneWidget);
      expect(find.text('Dismiss'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(retried, isTrue);
      expect(find.text('Backend Error'), findsNothing);
    });

    testWidgets('Prevents duplicate modal stacking with single active guard', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  BackendErrorAlert.show(ctx, message: 'First error', onRetry: () {});
                  BackendErrorAlert.show(ctx, message: 'Second duplicate error', onRetry: () {});
                },
                child: const Text('Trigger Duplicate'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Duplicate'));
      await tester.pumpAndSettle();

      expect(find.text('First error'), findsOneWidget);
      expect(find.text('Second duplicate error'), findsNothing);
      expect(BackendErrorAlert.isShowing, isTrue);

      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();

      expect(BackendErrorAlert.isShowing, isFalse);
    });
  });

  group('HomeScreen Location Gate & Backend Error Integration Tests', () {
    testWidgets('Shows LocationGate when device GPS location is absent', (tester) async {
      LocationService.testLocationOverride = null;
      LocationService.testFailureOverride = LocationFailureReason.permissionDenied;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: HomeScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LocationGate), findsOneWidget);
      expect(find.byType(SpinningWheelWidget), findsNothing);
    });

    testWidgets('Surfaces BackendErrorAlert when candidate fetching encounters an error', (tester) async {
      final mockClient = MockErrorApiClient()..shouldFail = true;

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

      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.byType(BackendErrorAlert), findsOneWidget);
      expect(find.text('Backend Error'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BackendErrorAlert),
          matching: find.textContaining('500 Internal Server Error'),
        ),
        findsOneWidget,
      );
    });
  });
}
