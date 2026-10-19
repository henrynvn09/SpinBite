import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/services/location_service.dart';
import 'package:app/widgets/spinning_wheel.dart';
import 'mocks/mock_api_client.dart';

void main() {
  final sampleCandidates = [
    WheelCandidate(id: '1', title: 'Pho', subtitle: 'Vietnamese', mode: 'dish', rating: 4.8),
    WheelCandidate(id: '2', title: 'Tacos', subtitle: 'Mexican', mode: 'dish', rating: 4.7),
  ];

  group('SpinningWheel Location Chip Widget Tests', () {
    testWidgets('Renders location chip with city name and no coordinates when provided', (tester) async {
      bool tapCalled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpinningWheelWidget(
              candidates: sampleCandidates,
              isSpinning: false,
              latitude: 32.9126,
              longitude: -96.6389,
              locationName: 'Garland, TX',
              onLocationTap: () => tapCalled = true,
              onSpinTriggered: () {},
              onWinnerSelected: (_) {},
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('spinning_wheel_location_chip')), findsOneWidget);
      expect(find.text('Garland, TX'), findsOneWidget);
      expect(find.textContaining('32.9126'), findsNothing);
      expect(find.textContaining('°'), findsNothing);
      expect(find.byIcon(Icons.location_on_rounded), findsOneWidget);
      expect(find.byIcon(Icons.sync_rounded), findsOneWidget);

      await tester.tap(find.byKey(const Key('spinning_wheel_location_chip')));
      expect(tapCalled, isTrue);
    });

    testWidgets('Renders Locating... with no coordinates when locationName is null', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpinningWheelWidget(
              candidates: sampleCandidates,
              isSpinning: false,
              latitude: 32.7767,
              longitude: -96.7970,
              locationName: null,
              onSpinTriggered: () {},
              onWinnerSelected: (_) {},
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('spinning_wheel_location_chip')), findsOneWidget);
      expect(find.text('Locating...'), findsOneWidget);
      expect(find.textContaining('32.7767'), findsNothing);
      expect(find.textContaining('°'), findsNothing);
    });

    testWidgets('Does not render location chip when coordinates are null', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpinningWheelWidget(
              candidates: sampleCandidates,
              isSpinning: false,
              latitude: null,
              longitude: null,
              onSpinTriggered: () {},
              onWinnerSelected: (_) {},
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('spinning_wheel_location_chip')), findsNothing);
    });
  });

  group('WheelNotifier Reverse Geocode Integration Tests', () {
    test('loadInitialData fetches locationName and populates state', () async {
      LocationService.testLocationOverride = const UserLocation(latitude: 32.9126, longitude: -96.6389);
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockLocationName = 'Garland, TX';

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.loadInitialData();

      final state = container.read(wheelProvider);
      expect(state.latitude, 32.9126);
      expect(state.longitude, -96.6389);
      expect(state.locationName, 'Garland, TX');
    });

    test('refreshLocation updates locationName when GPS coordinates change', () async {
      LocationService.testLocationOverride = const UserLocation(latitude: 33.0198, longitude: -96.6989);
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockLocationName = 'Plano, TX';

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.refreshLocation();

      final state = container.read(wheelProvider);
      expect(state.latitude, 33.0198);
      expect(state.longitude, -96.6989);
      expect(state.locationName, 'Plano, TX');
    });
  });
}
