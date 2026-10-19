import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:app/models/wheel_candidate.dart';
import 'package:app/models/history_entry.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/history_service.dart';
import 'mocks/mock_api_client.dart';

void main() {
  group('HistoryService & Error State Tests', () {
    test('Records history entries and retrieves them', () async {
      final service = InMemoryHistoryService();
      final candidate = WheelCandidate(
        id: 'c1',
        title: 'Pho Bac',
        subtitle: 'Vietnamese',
        mode: 'restaurant',
        rating: 4.8,
      );

      final entry = HistoryEntry.fromCandidate(candidate);
      await service.addHistory(entry);

      final history = await service.getHistory();
      expect(history.length, 1);
      expect(history.first.title, 'Pho Bac');
      expect(history.first.mode, SpinMode.restaurant);

      await service.clearHistory();
      final cleared = await service.getHistory();
      expect(cleared.isEmpty, true);
    });

    test('Toggles bookmarks correctly', () async {
      final service = InMemoryHistoryService();
      final candidate = WheelCandidate(
        id: 'b1',
        title: 'Tacos Y Mas',
        subtitle: 'Mexican',
        mode: 'restaurant',
        rating: 4.7,
      );

      final added = await service.toggleBookmark(candidate);
      expect(added, true);
      expect(await service.isBookmarked('b1'), true);

      final removed = await service.toggleBookmark(candidate);
      expect(removed, false);
      expect(await service.isBookmarked('b1'), false);
    });

    test('WheelNotifier handles network errors gracefully and allows retry', () async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.shouldThrow = true;

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.loadCandidates();

      final state = container.read(wheelProvider);
      expect(state.hasError, true);
      expect(state.errorMessage, contains('Mock Network Error'));
      expect(state.candidates.isEmpty, true);

      // Now resolve network error and retry
      mockClient.shouldThrow = false;
      await notifier.loadCandidates();

      final recoveredState = container.read(wheelProvider);
      expect(recoveredState.hasError, false);
      expect(recoveredState.errorMessage, isNull);
      expect(recoveredState.candidates.isNotEmpty, true);
    });

    test('Persists and loads dietary preferences in history service', () async {
      final service = InMemoryHistoryService();
      final initial = await service.getDietaryPreferences();
      expect(initial.isEmpty, true);

      await service.saveDietaryPreferences({'VEGAN', 'HALAL'});
      final saved = await service.getDietaryPreferences();
      expect(saved.contains('VEGAN'), true);
      expect(saved.contains('HALAL'), true);
      expect(saved.length, 2);
    });

    test('WheelNotifier toggles dietary preferences and propagates filter to API client', () async {
      final mockClient = MockSpinBiteApiClient();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.loadCandidates();

      notifier.toggleDietary('VEGAN');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(container.read(wheelProvider).dietaryPreferences.contains('VEGAN'), true);
      expect(mockClient.lastDietary?.contains('VEGAN'), true);

      notifier.toggleDietary('VEGAN');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(container.read(wheelProvider).dietaryPreferences.contains('VEGAN'), false);
    });

    test('WheelNotifier enforces minimum 2 candidates on veto', () async {
      final mockClient = MockSpinBiteApiClient();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.loadCandidates();

      expect(container.read(wheelProvider).candidates.length, 8);
      final vetoed = notifier.vetoCandidate('1');
      expect(vetoed, true);
      expect(container.read(wheelProvider).candidates.length, 7);
      expect(container.read(wheelProvider).candidates.any((c) => c.id == '1'), false);

      // Artificially reduce to 2 candidates
      while (container.read(wheelProvider).candidates.length > 2) {
        final nextId = container.read(wheelProvider).candidates.first.id;
        notifier.vetoCandidate(nextId);
      }
      expect(container.read(wheelProvider).candidates.length, 2);

      // Attempting to veto when <= 2 candidates must fail
      final remainingId = container.read(wheelProvider).candidates.first.id;
      final vetoRejected = notifier.vetoCandidate(remainingId);
      expect(vetoRejected, false);
      expect(container.read(wheelProvider).candidates.length, 2);
    });

    test('WheelNotifier setMode propagates cuisine and dish parameters', () async {
      final mockClient = MockSpinBiteApiClient();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.setMode('dish', cuisine: 'Vietnamese');

      expect(container.read(wheelProvider).activeMode, 'dish');
      expect(container.read(wheelProvider).selectedCuisine, 'Vietnamese');
      expect(mockClient.lastMode, 'dish');
      expect(mockClient.lastCuisine, 'Vietnamese');

      await notifier.setMode('restaurant', dish: 'Phở Bò');
      expect(container.read(wheelProvider).activeMode, 'restaurant');
      expect(container.read(wheelProvider).selectedDish, 'Phở Bò');
      expect(mockClient.lastMode, 'restaurant');
      expect(mockClient.lastDish, 'Phở Bò');
    });

    test('WheelNotifier blocks toggleListView, setLocation, and veto while isSpinning', () async {
      final mockClient = MockSpinBiteApiClient();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.loadCandidates();

      notifier.setSpinning(true);
      expect(container.read(wheelProvider).isSpinning, true);

      // Attempt toggleListView
      notifier.toggleListView();
      expect(container.read(wheelProvider).isListView, false);

      // Attempt veto
      final vetoResult = notifier.vetoCandidate('1');
      expect(vetoResult, false);
      expect(container.read(wheelProvider).candidates.length, 8);

      // Attempt setLocation
      await notifier.setLocation(40.7128, -74.0060);
      expect(container.read(wheelProvider).latitude, 32.7767);

      // Release spinning state
      notifier.setSpinning(false);
      notifier.toggleListView();
      expect(container.read(wheelProvider).isListView, true);
    });

    test('HttpSpinBiteApiClient returns empty list on non-list 200 response', () async {
      // Use fake HTTP client responding with JSON null
      final client = FakeHttpClient((request) async {
        if (request.url.path.contains('/wheel/candidates')) {
          return FakeHttpResponse(200, 'null');
        }
        return FakeHttpResponse(200, '[]');
      });

      final apiClient = HttpSpinBiteApiClient(baseUrl: 'http://test', client: client);
      final result = await apiClient.getWheelCandidates(mode: 'restaurant', lat: 32.7767, lng: -96.7970);
      expect(result.isEmpty, true);
    });
  });
}

class FakeHttpClient extends Fake implements http.Client {
  final Future<FakeHttpResponse> Function(http.BaseRequest request) _handler;
  FakeHttpClient(this._handler);

  @override
  Future<http.Response> get(Uri url, {Map<String, String>? headers}) async {
    final req = http.Request('GET', url);
    final res = await _handler(req);
    return http.Response(res.body, res.statusCode);
  }
}

class FakeHttpResponse {
  final int statusCode;
  final String body;
  FakeHttpResponse(this.statusCode, this.body);
}
