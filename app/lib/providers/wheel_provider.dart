import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/config/app_config.dart';
import 'package:app/config/feature_flags.dart';
import 'package:app/models/dietary_preference.dart';
import 'package:app/models/history_entry.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/history_service.dart';
import 'package:app/services/location_service.dart';
import 'package:app/services/log_service.dart';

class ServerEndpointNotifier extends Notifier<String> {
  @override
  String build() {
    return AppConfig.remoteBaseUrl;
  }

  void setEndpoint(String endpoint) {
    state = endpoint;
  }
}

final serverEndpointProvider =
    NotifierProvider<ServerEndpointNotifier, String>(ServerEndpointNotifier.new);

final apiClientProvider = Provider<SpinBiteApiClient>((ref) {
  final endpoint = ref.watch(serverEndpointProvider);
  return HttpSpinBiteApiClient(baseUrl: endpoint);
});

final historyServiceProvider = Provider<HistoryService>((ref) {
  return LocalHistoryService();
});

class WheelState {
  final String activeMode; // cuisine, dish, restaurant
  final Set<String> selectedCuisines;
  final String? selectedDish;
  final WheelCandidate? lastDishCandidate;
  final List<WheelCandidate> candidates;
  final List<WheelCandidate> candidatePool;
  final Set<String> excludedCandidateIds;
  final bool isLoading;
  final bool isSpinning;
  final bool isListView;
  final Set<String> dietaryPreferences;
  final String? errorMessage;
  final double? latitude;
  final double? longitude;
  final String? locationName;
  final LocationFailureReason? locationFailureReason;
  final bool isRequestingLocation;
  final double radiusMiles;
  final int dishPoolSize;
  final int restaurantPoolSize;
  final List<String> availableCuisines;
  final List<HistoryEntry> history;
  final List<WheelCandidate> bookmarks;
  final bool useRemoteServer;
  final String serverEndpoint;
  final Map<String, List<WheelCandidate>> modeCache;
  final bool useGoogleMapData;
  final bool isGoogleMapFallback;
  final double minRating;
  final int minReviewCount;

  bool get hasLocation => latitude != null && longitude != null;
  bool get isGoogleMapMode =>
      useGoogleMapData ||
      isGoogleMapFallback ||
      (candidates.isNotEmpty && candidates.any((c) => c.id.startsWith('gp_')));
  SpinMode get spinMode => SpinMode.fromString(activeMode);
  bool get hasError => errorMessage != null;
  List<WheelCandidate> get effectiveCandidatePool {
    if (candidatePool.isNotEmpty) return candidatePool;
    final cached = modeCache[activeMode];
    if (cached != null && cached.isNotEmpty) return cached;
    return candidates;
  }
  String? get selectedCuisine => selectedCuisines.isEmpty
      ? null
      : (selectedCuisines.length == 1 ? selectedCuisines.first : selectedCuisines.join(','));

  WheelState({
    this.activeMode = 'restaurant',
    String? selectedCuisine,
    Set<String>? selectedCuisines,
    this.selectedDish,
    this.lastDishCandidate,
    this.candidates = const [],
    this.candidatePool = const [],
    this.excludedCandidateIds = const {},
    this.isLoading = false,
    this.isSpinning = false,
    this.isListView = false,
    this.dietaryPreferences = const {},
    this.errorMessage,
    this.latitude,
    this.longitude,
    this.locationName,
    this.locationFailureReason,
    this.isRequestingLocation = false,
    double? radiusMiles,
    int? dishPoolSize,
    int? restaurantPoolSize,
    this.availableCuisines = const [],
    this.history = const [],
    this.bookmarks = const [],
    this.useRemoteServer = true,
    String? serverEndpoint,
    Map<String, List<WheelCandidate>>? modeCache,
    this.useGoogleMapData = false,
    this.isGoogleMapFallback = false,
    this.minRating = 0.0,
    this.minReviewCount = 0,
  })  : selectedCuisines = selectedCuisines ??
            (selectedCuisine != null ? {selectedCuisine} : const {}),
        radiusMiles = radiusMiles ?? AppConfig.defaultRadiusMiles,
        dishPoolSize = dishPoolSize ?? AppConfig.defaultDishPoolSize,
        restaurantPoolSize = restaurantPoolSize ?? 8,
        modeCache = modeCache ?? const {},
        serverEndpoint = serverEndpoint ?? AppConfig.remoteBaseUrl;

  WheelState copyWith({
    String? activeMode,
    String? selectedCuisine,
    Set<String>? selectedCuisines,
    bool clearCuisine = false,
    String? selectedDish,
    bool clearDish = false,
    WheelCandidate? lastDishCandidate,
    bool clearLastDishCandidate = false,
    List<WheelCandidate>? candidates,
    List<WheelCandidate>? candidatePool,
    Set<String>? excludedCandidateIds,
    bool? isLoading,
    bool? isSpinning,
    bool? isListView,
    Set<String>? dietaryPreferences,
    String? errorMessage,
    bool clearError = false,
    double? latitude,
    bool clearLocation = false,
    double? longitude,
    String? locationName,
    bool clearLocationName = false,
    LocationFailureReason? locationFailureReason,
    bool clearLocationFailureReason = false,
    bool? isRequestingLocation,
    double? radiusMiles,
    int? dishPoolSize,
    int? restaurantPoolSize,
    List<String>? availableCuisines,
    List<HistoryEntry>? history,
    List<WheelCandidate>? bookmarks,
    bool? useRemoteServer,
    String? serverEndpoint,
    Map<String, List<WheelCandidate>>? modeCache,
    bool? useGoogleMapData,
    bool? isGoogleMapFallback,
    double? minRating,
    int? minReviewCount,
  }) {
    Set<String> resolvedCuisines;
    if (clearCuisine) {
      resolvedCuisines = const {};
    } else if (selectedCuisines != null) {
      resolvedCuisines = selectedCuisines;
    } else if (selectedCuisine != null) {
      resolvedCuisines = {selectedCuisine};
    } else {
      resolvedCuisines = this.selectedCuisines;
    }

    return WheelState(
      activeMode: activeMode ?? this.activeMode,
      selectedCuisines: resolvedCuisines,
      selectedDish: clearDish ? null : (selectedDish ?? this.selectedDish),
      lastDishCandidate: clearLastDishCandidate
          ? null
          : (lastDishCandidate ?? this.lastDishCandidate),
      candidates: candidates ?? this.candidates,
      candidatePool: candidatePool ?? (candidates != null && candidatePool == null ? candidates : this.candidatePool),
      excludedCandidateIds: excludedCandidateIds ?? this.excludedCandidateIds,
      isLoading: isLoading ?? this.isLoading,
      isSpinning: isSpinning ?? this.isSpinning,
      isListView: isListView ?? this.isListView,
      dietaryPreferences: dietaryPreferences ?? this.dietaryPreferences,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      latitude: clearLocation ? null : (latitude ?? this.latitude),
      longitude: clearLocation ? null : (longitude ?? this.longitude),
      locationName: clearLocation ? null : (clearLocationName ? null : (locationName ?? this.locationName)),
      locationFailureReason: clearLocationFailureReason
          ? null
          : (locationFailureReason ?? this.locationFailureReason),
      isRequestingLocation: isRequestingLocation ?? this.isRequestingLocation,
      radiusMiles: radiusMiles ?? this.radiusMiles,
      dishPoolSize: dishPoolSize ?? this.dishPoolSize,
      restaurantPoolSize: restaurantPoolSize ?? this.restaurantPoolSize,
      availableCuisines: availableCuisines ?? this.availableCuisines,
      history: history ?? this.history,
      bookmarks: bookmarks ?? this.bookmarks,
      useRemoteServer: useRemoteServer ?? this.useRemoteServer,
      serverEndpoint: serverEndpoint ?? this.serverEndpoint,
      modeCache: modeCache ?? this.modeCache,
      useGoogleMapData: useGoogleMapData ?? this.useGoogleMapData,
      isGoogleMapFallback: isGoogleMapFallback ?? this.isGoogleMapFallback,
      minRating: minRating ?? this.minRating,
      minReviewCount: minReviewCount ?? this.minReviewCount,
    );
  }
}

class WheelNotifier extends Notifier<WheelState> {
  SpinBiteApiClient get _client => ref.read(apiClientProvider);
  HistoryService get _historyService => ref.read(historyServiceProvider);
  int _requestSeq = 0;
  int _renewTapCount = 0;

  Future<SharedPreferences?> _getPrefs() async {
    try {
      if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
        return null;
      }
    } catch (_) {}
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  @override
  WheelState build() {
    final initialMode = FeatureFlags.cuisineMode == CuisineMode.disabled ? 'restaurant' : 'cuisine';
    Future.microtask(() => loadInitialData());
    return WheelState(
      activeMode: initialMode,
      latitude: LocationService.testLocationOverride?.latitude,
      longitude: LocationService.testLocationOverride?.longitude,
    );
  }

  Future<void> loadInitialData() async {
    try {
      final prefs = await _getPrefs();
      if (prefs != null) {
        if (prefs.containsKey('use_remote_server')) {
          await prefs.remove('use_remote_server');
        }
        ref.read(serverEndpointProvider.notifier).setEndpoint(AppConfig.remoteBaseUrl);
        if (ref.mounted) {
          state = state.copyWith(useRemoteServer: true, serverEndpoint: AppConfig.remoteBaseUrl);
        }
        final savedGoogle = prefs.getBool('use_google_map_data');
        if (savedGoogle != null && ref.mounted) {
          state = state.copyWith(
            useGoogleMapData: savedGoogle,
            activeMode: savedGoogle ? 'restaurant' : state.activeMode,
          );
        }
        final savedRestPool = prefs.getInt('restaurant_pool_size');
        if (savedRestPool != null && ref.mounted) {
          state = state.copyWith(restaurantPoolSize: savedRestPool.clamp(2, 20));
        }
      }
    } catch (_) {}

    try {
      final history = await _historyService.getHistory();
      final bookmarks = await _historyService.getBookmarks();
      final dietary = await _historyService.getDietaryPreferences();
      List<String> cuisines = [];
      try {
        cuisines = await _client.getCuisines();
      } catch (_) {}
      if (!ref.mounted) return;
      state = state.copyWith(
        history: history,
        bookmarks: bookmarks,
        dietaryPreferences: dietary,
        availableCuisines: cuisines,
      );
    } catch (_) {}
    if (!ref.mounted) return;
    state = state.copyWith(isRequestingLocation: true);
    try {
      final locResult = await LocationService.requestPosition();
      if (locResult.isSuccess && ref.mounted) {
        final userLoc = locResult.location!;
        LogService.instance.info('LOCATION', 'Acquired user GPS: ${userLoc.latitude}, ${userLoc.longitude}');
        state = state.copyWith(
          latitude: userLoc.latitude,
          longitude: userLoc.longitude,
          clearLocationFailureReason: true,
          isRequestingLocation: false,
        );
        _fetchLocationName(userLoc.latitude, userLoc.longitude);
        await prefetchCandidates();
      } else if (ref.mounted) {
        LogService.instance.warn('LOCATION', 'Initial GPS lookup failed: ${locResult.failureReason}');
        state = state.copyWith(
          locationFailureReason: locResult.failureReason,
          isRequestingLocation: false,
          isLoading: false,
        );
      }
    } catch (e) {
      LogService.instance.warn('LOCATION', 'Initial GPS lookup exception: $e');
      if (ref.mounted) {
        state = state.copyWith(
          locationFailureReason: LocationFailureReason.timeoutOrError,
          isRequestingLocation: false,
          isLoading: false,
        );
      }
    }
  }

  Future<List<WheelCandidate>> _fetchCandidatesWithFallback({
    required String mode,
    required String? cuisine,
    required String? dish,
    required int count,
  }) async {
    if (!state.hasLocation) {
      throw Exception('Device GPS location is required to search for food options.');
    }
    final lat = state.latitude!;
    final lng = state.longitude!;
    final provider = state.useGoogleMapData ? 'google' : null;
    final minRating = state.minRating > 0 ? state.minRating : null;
    final minReviews = state.minReviewCount > 0 ? state.minReviewCount : null;
    final dietary = state.dietaryPreferences.toList();
    final radius = state.radiusMiles * 1609.34;

    try {
      return await _client.getWheelCandidates(
        mode: mode,
        cuisine: cuisine,
        dish: dish,
        dietary: dietary,
        lat: lat,
        lng: lng,
        radius: radius,
        count: count,
        provider: provider,
        minRating: minRating,
        minReviews: minReviews,
      );
    } catch (e) {
      if (provider != null) {
        return await _client.getWheelCandidates(
          mode: mode,
          cuisine: cuisine,
          dish: dish,
          dietary: dietary,
          lat: lat,
          lng: lng,
          radius: radius,
          count: count,
          provider: null,
          minRating: minRating,
          minReviews: minReviews,
        );
      }
      rethrow;
    }
  }

  Future<void> prefetchCandidates() async {
    if (!state.hasLocation) return;
    final seq = ++_requestSeq;
    if (!ref.mounted) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      Object? lastError;
      final modes = state.useGoogleMapData ? ['restaurant'] : ['cuisine', 'dish', 'restaurant'];
      final futures = modes.map((m) async {
        final count = m == 'dish' ? state.dishPoolSize : (m == 'cuisine' ? 8 : 20);
        try {
          final res = await _fetchCandidatesWithFallback(
            mode: m,
            cuisine: m == 'dish' ? state.selectedCuisine : null,
            dish: null,
            count: count,
          );
          return MapEntry(m, res);
        } catch (e) {
          lastError = e;
          return MapEntry(m, <WheelCandidate>[]);
        }
      });

      final results = await Future.wait(futures);
      if (!ref.mounted || seq != _requestSeq) return;

      final cache = Map<String, List<WheelCandidate>>.from(state.modeCache);
      for (final entry in results) {
        if (entry.value.isNotEmpty) {
          cache[entry.key] = entry.value;
        }
      }

      final activePool = cache[state.activeMode] ?? (cache['restaurant'] ?? state.candidates);
      if (activePool.isEmpty && lastError != null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: lastError.toString(),
        );
        return;
      }
      final hasGp = activePool.any((c) => c.id.startsWith('gp_')) ||
          cache.values.any((list) => list.any((c) => c.id.startsWith('gp_')));
      final isFallback = hasGp && !state.useGoogleMapData;
      final resolvedMode = (state.useGoogleMapData || isFallback) ? 'restaurant' : state.activeMode;
      final targetSliceCount = resolvedMode == 'dish'
          ? state.dishPoolSize
          : (resolvedMode == 'cuisine' ? activePool.length : state.restaurantPoolSize);
      final activeCandidates = activePool.take(targetSliceCount).toList();

      state = state.copyWith(
        modeCache: cache,
        candidates: activeCandidates,
        candidatePool: activePool,
        excludedCandidateIds: const {},
        isLoading: false,
        clearError: true,
        isGoogleMapFallback: isFallback,
        activeMode: resolvedMode,
      );
    } catch (e) {
      if (!ref.mounted || seq != _requestSeq) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> toggleServerMode([bool useRemote = true]) async {
    final endpoint = AppConfig.remoteBaseUrl;
    ref.read(serverEndpointProvider.notifier).setEndpoint(endpoint);
    state = state.copyWith(
      useRemoteServer: true,
      serverEndpoint: endpoint,
      modeCache: const {},
    );
    try {
      final prefs = await _getPrefs();
      if (prefs != null && prefs.containsKey('use_remote_server')) {
        await prefs.remove('use_remote_server');
      }
    } catch (_) {}
    try {
      final cuisines = await _client.getCuisines();
      if (!ref.mounted) return;
      state = state.copyWith(availableCuisines: cuisines);
    } catch (_) {}
    await prefetchCandidates();
  }

  Future<void> loadHistoryAndBookmarks() async {
    try {
      final history = await _historyService.getHistory();
      final bookmarks = await _historyService.getBookmarks();
      if (!ref.mounted) return;
      state = state.copyWith(history: history, bookmarks: bookmarks);
    } catch (_) {}
  }

  void setRadiusMiles(double miles) {
    if (state.isSpinning) return;
    final clamped = miles.clamp(1.0, 40.0);
    if ((state.radiusMiles - clamped).abs() < 0.05) return;
    state = state.copyWith(radiusMiles: clamped, modeCache: const {});
    loadCandidates();
  }

  void setDishPoolSize(int size) {
    if (state.isSpinning) return;
    final clamped = size.clamp(2, 100);
    if (state.dishPoolSize == clamped) return;
    final updatedCache = Map<String, List<WheelCandidate>>.from(state.modeCache)..remove('dish');
    state = state.copyWith(dishPoolSize: clamped, modeCache: updatedCache);
    if (state.activeMode == 'dish') {
      loadCandidates();
    }
  }

  void setRestaurantPoolSize(int size) {
    if (state.isSpinning) return;
    final clamped = size.clamp(2, 20);
    if (state.restaurantPoolSize == clamped) return;
    _getPrefs().then((prefs) {
      prefs?.setInt('restaurant_pool_size', clamped);
    });
    final pool = state.effectiveCandidatePool;
    final newCandidates = pool.take(clamped).toList();
    state = state.copyWith(
      restaurantPoolSize: clamped,
      candidates: newCandidates.isNotEmpty ? newCandidates : state.candidates,
      candidatePool: pool,
    );
    if (pool.length < clamped) {
      loadCandidates();
    }
  }

  void selectCuisine(String? cuisine) {
    if (state.isSpinning) return;
    if (cuisine == null) {
      selectCuisines(const {});
      return;
    }
    selectCuisines({cuisine});
  }

  void selectCuisines(Set<String> cuisines) {
    if (state.isSpinning) return;
    if (setEquals(state.selectedCuisines, cuisines) && state.activeMode == 'dish') return;
    final updatedCache = Map<String, List<WheelCandidate>>.from(state.modeCache)..remove('dish');
    state = state.copyWith(
      activeMode: 'dish',
      selectedCuisines: cuisines,
      clearCuisine: cuisines.isEmpty,
      selectedDish: null,
      clearDish: true,
      modeCache: updatedCache,
    );
    loadCandidates();
  }

  void toggleCuisine(String cuisine) {
    if (state.isSpinning) return;
    final updated = Set<String>.from(state.selectedCuisines);
    if (updated.contains(cuisine)) {
      updated.remove(cuisine);
    } else {
      updated.add(cuisine);
    }
    selectCuisines(updated);
  }

  void clearCuisines() {
    selectCuisines(const {});
  }

  Future<void> recordWinner(WheelCandidate winner) async {
    final entry = HistoryEntry.fromCandidate(winner);
    try {
      await _historyService.addHistory(entry);
      if (!ref.mounted) return;
      final updatedHistory = [entry, ...state.history.where((h) => h.id != entry.id).take(49)];
      state = state.copyWith(
        history: updatedHistory,
        lastDishCandidate: winner.mode == 'dish' ? winner : state.lastDishCandidate,
      );
    } catch (_) {}
  }

  Future<void> toggleBookmark(WheelCandidate candidate) async {
    try {
      final isNowBookmarked = await _historyService.toggleBookmark(candidate);
      if (!ref.mounted) return;
      List<WheelCandidate> updated;
      if (isNowBookmarked) {
        updated = [candidate, ...state.bookmarks];
      } else {
        updated = state.bookmarks.where((b) => b.id != candidate.id).toList();
      }
      state = state.copyWith(bookmarks: updated);
    } catch (_) {}
  }

  Future<void> setLocation(double lat, double lng) async {
    if (state.isSpinning) return;
    state = state.copyWith(latitude: lat, longitude: lng, modeCache: const {});
    await loadCandidates();
  }

  Future<void> setMode(String mode, {String? cuisine, String? dish, WheelCandidate? dishCandidate}) async {
    if (state.isSpinning) return;
    if (state.activeMode == mode &&
        state.selectedCuisine == cuisine &&
        state.selectedDish == dish &&
        dishCandidate == null) {
      return;
    }

    final updatedCache = Map<String, List<WheelCandidate>>.from(state.modeCache);
    if (state.candidates.isNotEmpty) {
      updatedCache[state.activeMode] = state.candidates;
    }

    final targetDishCandidate = dishCandidate ??
        (dish != null && state.lastDishCandidate?.title == dish ? state.lastDishCandidate : null) ??
        (state.activeMode == 'dish' && state.candidates.isNotEmpty
            ? (state.lastDishCandidate ?? state.candidates.first)
            : state.lastDishCandidate);

    if (state.activeMode == 'dish' && targetDishCandidate != null) {
      final dishList = updatedCache['dish'] ?? [];
      if (!dishList.any((c) => c.id == targetDishCandidate.id || c.title == targetDishCandidate.title)) {
        updatedCache['dish'] = [targetDishCandidate, ...dishList];
      }
    }

    final cached = updatedCache[mode];
    if (cached != null && cached.isNotEmpty && cuisine == null && dish == null) {
      List<WheelCandidate> restored = cached;
      if (mode == 'dish' && targetDishCandidate != null) {
        if (!restored.any((c) => c.id == targetDishCandidate.id || c.title == targetDishCandidate.title)) {
          restored = [targetDishCandidate, ...restored];
        }
      }

      state = state.copyWith(
        activeMode: mode,
        selectedCuisine: null,
        clearCuisine: true,
        selectedDish: null,
        clearDish: true,
        lastDishCandidate: targetDishCandidate,
        candidates: restored,
        candidatePool: restored,
        excludedCandidateIds: const {},
        modeCache: updatedCache,
        isLoading: false,
        clearError: true,
      );
      return;
    }

    state = state.copyWith(
      activeMode: mode,
      selectedCuisine: cuisine,
      clearCuisine: cuisine == null,
      selectedDish: dish,
      clearDish: dish == null,
      lastDishCandidate: targetDishCandidate,
      modeCache: updatedCache,
    );
    await loadCandidates();
  }

  Future<void> setSpinMode(SpinMode mode) async {
    await setMode(mode.value);
  }

  Future<void> refreshCurrentMode() async {
    if (state.isSpinning) return;
    if (!state.hasLocation) return;
    _renewTapCount++;

    // 1. Instant local shuffle from candidate pool
    final pool = List<WheelCandidate>.from(state.effectiveCandidatePool);
    if (pool.isNotEmpty) {
      pool.shuffle();
      final targetCount = state.activeMode == 'dish'
          ? state.dishPoolSize
          : (state.activeMode == 'cuisine' ? pool.length : state.restaurantPoolSize);
      List<WheelCandidate> newSlices = pool.take(targetCount).toList();
      if (state.activeMode == 'dish' && state.lastDishCandidate != null) {
        if (!newSlices.any((c) => c.id == state.lastDishCandidate!.id || c.title == state.lastDishCandidate!.title)) {
          newSlices = [state.lastDishCandidate!, ...newSlices.take(targetCount > 1 ? targetCount - 1 : 1)];
        }
      }
      state = state.copyWith(
        candidates: newSlices,
        candidatePool: pool,
        clearError: true,
      );
    }

    // 2. Odd tap background replenishment (1st, 3rd, 5th, etc.) or if pool is empty
    final isOddTap = (_renewTapCount % 2 == 1);
    if (isOddTap || pool.isEmpty) {
      final seq = ++_requestSeq;
      try {
        final count = state.activeMode == 'dish' ? state.dishPoolSize : 20;
        final provider = state.useGoogleMapData ? 'google' : null;
        final minRating = state.minRating > 0 ? state.minRating : null;
        final minReviews = state.minReviewCount > 0 ? state.minReviewCount : null;
        List<WheelCandidate> fetched;
        try {
          fetched = await _client.getWheelCandidates(
            mode: state.activeMode,
            cuisine: state.selectedCuisine,
            dish: state.selectedDish,
            dietary: state.dietaryPreferences.toList(),
            lat: state.latitude!,
            lng: state.longitude!,
            radius: state.radiusMiles * 1609.34,
            count: count,
            provider: provider,
            minRating: minRating,
            minReviews: minReviews,
          );
        } catch (e) {
          if (provider != null) {
            try {
              fetched = await _client.getWheelCandidates(
                mode: state.activeMode,
                cuisine: state.selectedCuisine,
                dish: state.selectedDish,
                dietary: state.dietaryPreferences.toList(),
                lat: state.latitude!,
                lng: state.longitude!,
                radius: state.radiusMiles * 1609.34,
                count: count,
                provider: null,
                minRating: minRating,
                minReviews: minReviews,
              );
            } catch (_) {
              rethrow;
            }
          } else {
            rethrow;
          }
        }
        if (!ref.mounted || seq != _requestSeq) return;

        // Deduplicate and prepend newly discovered candidates so new places surface
        final existingIds = state.candidatePool.map((c) => c.id).toSet();
        final newItems = <WheelCandidate>[];
        for (final item in fetched) {
          if (!existingIds.contains(item.id)) {
            newItems.add(item);
            existingIds.add(item.id);
          }
        }
        final mergedPool = [...newItems, ...state.candidatePool];

        final bool newIsFallback;
        if (mergedPool.isNotEmpty) {
          newIsFallback = mergedPool.any((c) => c.id.startsWith('gp_')) && !state.useGoogleMapData;
        } else {
          newIsFallback = state.isGoogleMapFallback;
        }
        final resolvedMode = (state.useGoogleMapData || newIsFallback) ? 'restaurant' : state.activeMode;

        final updatedCache = Map<String, List<WheelCandidate>>.from(state.modeCache);
        if (state.selectedCuisine == null && state.selectedDish == null) {
          updatedCache[resolvedMode] = mergedPool;
        }

        final targetCount = resolvedMode == 'dish'
            ? state.dishPoolSize
            : (resolvedMode == 'cuisine' ? mergedPool.length : state.restaurantPoolSize);
        final currentSlices = mergedPool.take(targetCount).toList();

        state = state.copyWith(
          candidates: currentSlices,
          candidatePool: mergedPool,
          modeCache: updatedCache,
          clearError: true,
          isGoogleMapFallback: newIsFallback,
          activeMode: resolvedMode,
        );
      } catch (e) {
        if (!ref.mounted || seq != _requestSeq) return;
        if (state.candidates.isEmpty) {
          state = state.copyWith(errorMessage: e.toString());
        }
      }
    }
  }

  void toggleListView() {
    if (state.isSpinning) return;
    state = state.copyWith(isListView: !state.isListView);
  }

  void toggleDietary(String flag) {
    if (state.isSpinning) return;
    final updated = Set<String>.from(state.dietaryPreferences);
    if (updated.contains(flag)) {
      updated.remove(flag);
    } else {
      updated.add(flag);
    }
    state = state.copyWith(dietaryPreferences: updated, modeCache: const {});
    _historyService.saveDietaryPreferences(updated);
    loadCandidates();
  }

  void toggleDietaryPreference(DietaryPreference preference) {
    toggleDietary(preference.key);
  }

  Future<void> setUseGoogleMapData(bool enabled) async {
    if (state.isSpinning) return;
    if (!state.hasLocation) return;
    state = state.copyWith(
      useGoogleMapData: enabled,
      activeMode: enabled ? 'restaurant' : state.activeMode,
      modeCache: const {},
    );
    try {
      final prefs = await _getPrefs();
      if (prefs != null) {
        await prefs.setBool('use_google_map_data', enabled);
      }
    } catch (_) {}
    await loadCandidates();
  }

  Future<void> refreshLocation() async {
    state = state.copyWith(isLoading: true, isRequestingLocation: true);
    try {
      final locResult = await LocationService.requestPosition();
      if (locResult.isSuccess && ref.mounted) {
        final loc = locResult.location!;
        LogService.instance.info('LOCATION', 'Refreshed user GPS: ${loc.latitude}, ${loc.longitude}');
        state = state.copyWith(
          latitude: loc.latitude,
          longitude: loc.longitude,
          clearLocationFailureReason: true,
          isRequestingLocation: false,
          modeCache: const {},
        );
        _fetchLocationName(loc.latitude, loc.longitude);
        await prefetchCandidates();
      } else {
        if (ref.mounted) {
          state = state.copyWith(
            isLoading: false,
            isRequestingLocation: false,
            locationFailureReason: locResult.failureReason,
          );
        }
      }
    } catch (e) {
      LogService.instance.warn('LOCATION', 'Refresh GPS failed: $e');
      if (ref.mounted) {
        state = state.copyWith(
          isLoading: false,
          isRequestingLocation: false,
          locationFailureReason: LocationFailureReason.timeoutOrError,
        );
      }
    }
  }

  Future<void> _fetchLocationName(double lat, double lng) async {
    try {
      final name = await _client.reverseGeocode(lat: lat, lng: lng);
      if (name != null && ref.mounted) {
        state = state.copyWith(locationName: name);
      }
    } catch (_) {}
  }

  void dismissError() {
    state = state.copyWith(clearError: true);
  }

  void setMinRating(double rating) {
    if (state.isSpinning) return;
    final clamped = (rating * 10).round() / 10.0;
    if ((state.minRating - clamped).abs() < 0.05) return;
    state = state.copyWith(minRating: clamped, modeCache: const {});
    loadCandidates();
  }

  void setMinReviewCount(int count) {
    if (state.isSpinning) return;
    final clamped = count.clamp(0, 1000);
    if (state.minReviewCount == clamped) return;
    state = state.copyWith(minReviewCount: clamped, modeCache: const {});
    loadCandidates();
  }

  void resetFilters() {
    if (state.isSpinning) return;
    state = state.copyWith(
      radiusMiles: AppConfig.defaultRadiusMiles,
      minRating: 0.0,
      minReviewCount: 0,
      modeCache: const {},
    );
    loadCandidates();
  }

  Future<void> loadCandidates() async {
    if (!state.hasLocation) return;
    final seq = ++_requestSeq;
    if (!ref.mounted) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final count = state.activeMode == 'dish'
          ? state.dishPoolSize
          : (state.activeMode == 'cuisine' ? 8 : 20);
      final candidates = await _fetchCandidatesWithFallback(
        mode: state.activeMode,
        cuisine: state.selectedCuisine,
        dish: state.selectedDish,
        count: count,
      );
      if (!ref.mounted) return;
      if (seq == _requestSeq) {
        final bool newIsFallback;
        if (candidates.isNotEmpty) {
          newIsFallback = candidates.any((c) => c.id.startsWith('gp_')) && !state.useGoogleMapData;
        } else {
          newIsFallback = state.isGoogleMapFallback;
        }
        final resolvedMode = (state.useGoogleMapData || newIsFallback) ? 'restaurant' : state.activeMode;

        List<WheelCandidate> finalCandidates = candidates;
        if (resolvedMode == 'dish' && state.lastDishCandidate != null) {
          if (!finalCandidates.any((c) => c.id == state.lastDishCandidate!.id || c.title == state.lastDishCandidate!.title)) {
            finalCandidates = [state.lastDishCandidate!, ...finalCandidates];
          }
        }

        final targetSliceCount = resolvedMode == 'dish'
            ? state.dishPoolSize
            : (resolvedMode == 'cuisine' ? finalCandidates.length : state.restaurantPoolSize);
        final finalSlices = finalCandidates.take(targetSliceCount).toList();

        final updatedCache = Map<String, List<WheelCandidate>>.from(state.modeCache);
        if (state.selectedCuisine == null && state.selectedDish == null) {
          updatedCache[resolvedMode] = finalCandidates;
        }
        state = state.copyWith(
          candidates: finalSlices,
          candidatePool: finalCandidates,
          excludedCandidateIds: const {},
          modeCache: updatedCache,
          isLoading: false,
          clearError: true,
          isGoogleMapFallback: newIsFallback,
          activeMode: resolvedMode,
        );
      }
    } catch (e) {
      if (!ref.mounted) return;
      if (seq == _requestSeq) {
        state = state.copyWith(isLoading: false, errorMessage: e.toString());
      }
    }
  }

  void setSpinning(bool spinning) {
    state = state.copyWith(isSpinning: spinning);
  }

  bool vetoCandidate(String candidateId) {
    if (state.isSpinning || state.candidates.length <= 2) return false;
    final updatedExcluded = Set<String>.from(state.excludedCandidateIds)..add(candidateId);
    final pool = state.effectiveCandidatePool;
    final remaining = state.candidates.where((c) => c.id != candidateId).toList();
    state = state.copyWith(
      candidatePool: pool,
      excludedCandidateIds: updatedExcluded,
      candidates: remaining,
    );
    return true;
  }
}

final wheelProvider = NotifierProvider<WheelNotifier, WheelState>(WheelNotifier.new);

