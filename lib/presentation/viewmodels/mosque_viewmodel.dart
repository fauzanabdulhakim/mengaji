import 'dart:async'; // Add this for StreamSubscription
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:geolocator/geolocator.dart'; // import Position if needed, though LatLng needs conversion
import 'package:latlong2/latlong.dart';
import 'package:mengaji/core/location/device_location_service.dart';
import 'package:mengaji/data/repositories/mosque_repository.dart';
import 'package:mengaji/domain/entities/mosque.dart';
import 'package:mengaji/domain/usecases/search_nearby_mosques_usecase.dart';
import 'package:mengaji/presentation/viewmodels/prayer_viewmodel.dart'; // Untuk akses location service provider

class MosqueState {
  final bool isLoading;
  final String? errorMessage;
  final LatLng? userLocation;
  final List<Mosque> mosques; // Filtered/Displayed mosques
  final List<Mosque> allMosques; // All fetched mosques (backup for search)
  final bool isFetchingRoute;
  final List<LatLng> routePoints;
  final int displayedCount;
  final String searchQuery;

  const MosqueState({
    this.isLoading = false,
    this.isFetchingRoute = false,
    this.errorMessage,
    this.userLocation,
    this.mosques = const [],
    this.allMosques = const [],
    this.routePoints = const [],
    this.displayedCount = 20,
    this.searchQuery = '',
  });

  MosqueState copyWith({
    bool? isLoading,
    bool? isFetchingRoute,
    String? errorMessage,
    LatLng? userLocation,
    List<Mosque>? mosques,
    List<Mosque>? allMosques,
    List<LatLng>? routePoints,
    int? displayedCount,
    String? searchQuery,
  }) {
    return MosqueState(
      isLoading: isLoading ?? this.isLoading,
      isFetchingRoute: isFetchingRoute ?? this.isFetchingRoute,
      errorMessage:
          errorMessage, // Reset error if not provided (or explicit null)
      userLocation: userLocation ?? this.userLocation,
      mosques: mosques ?? this.mosques,
      allMosques: allMosques ?? this.allMosques,
      routePoints: routePoints ?? this.routePoints,
      displayedCount: displayedCount ?? this.displayedCount,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class MosqueNotifier extends StateNotifier<MosqueState> {
  final SearchNearbyMosquesUseCase _searchNearbyMosquesUseCase;
  final MosqueRepository _repository;
  final DeviceLocationService _locationService;

  StreamSubscription<Position>? _positionStreamSubscription;

  MosqueNotifier(
    this._searchNearbyMosquesUseCase,
    this._repository,
    this._locationService,
  ) : super(const MosqueState());

  @override
  void dispose() {
    stopListeningLocation();
    super.dispose();
  }

  void startListeningLocation() {
    stopListeningLocation(); // Cancell previous subscription if any

    // Using simple listen, handle error?
    _positionStreamSubscription = _locationService.getPositionStream().listen(
      (position) {
        final newLocation = LatLng(position.latitude, position.longitude);

        // Only update if location actually changed significantly (optional optimization)
        // Recalculate distances for all mosques (both displayed and backup)
        const distance = Distance();

        final updatedAllMosques = state.allMosques.map((m) {
          final dist = distance(newLocation, LatLng(m.lat, m.lng));
          return m.copyWith(distance: dist);
        }).toList();

        // Re-apply filter if needed, OR just map the current mosques if we trust the filter logic is simple
        // Securest way is re-filter from updatedAllMosques based on searchQuery
        final filteredMosques = _filterMosques(
          updatedAllMosques,
          state.searchQuery,
        );

        state = state.copyWith(
          userLocation: newLocation,
          allMosques: updatedAllMosques,
          mosques: filteredMosques,
        );
      },
      onError: (error) {
        // Handle stream error if necessary, or just ignore
      },
    );
  }

  void stopListeningLocation() {
    _positionStreamSubscription?.cancel();
    _positionStreamSubscription = null;
  }

  Future<void> fetchNearbyMosques() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final position = await _locationService.getCurrentPosition();
      if (position == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Gagal mendapatkan lokasi. Pastikan GPS aktif.',
        );
        return;
      }

      final userLatLng = LatLng(position.latitude, position.longitude);

      // Update lokasi user di state
      state = state.copyWith(userLocation: userLatLng);

      // Fetch data menggunakan use case
      final mosques = await _searchNearbyMosquesUseCase(
        lat: position.latitude,
        lng: position.longitude,
      );

      // Urutkan berdasarkan jarak (terdekat)
      final distance = const Distance();
      final sortedMosques = mosques.map((m) {
        final dist = distance(userLatLng, LatLng(m.lat, m.lng));
        return m.copyWith(distance: dist);
      }).toList()..sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));

      state = state.copyWith(
        isLoading: false,
        allMosques: sortedMosques,
        mosques: sortedMosques,
        displayedCount: 20,
        searchQuery: '',
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  void searchMosques(String query) {
    if (query == state.searchQuery) return;

    final filtered = _filterMosques(state.allMosques, query);
    state = state.copyWith(
      searchQuery: query,
      mosques: filtered,
      displayedCount: 20, // Reset displayed count on new search
    );
  }

  List<Mosque> _filterMosques(List<Mosque> mosques, String query) {
    if (query.isEmpty) return mosques;
    final lowerQuery = query.toLowerCase();
    return mosques.where((m) {
      return m.name.toLowerCase().contains(lowerQuery) ||
          (m.address ?? '').toLowerCase().contains(lowerQuery);
    }).toList();
  }

  Future<void> fetchRoute(LatLng destination) async {
    final userLoc = state.userLocation;
    if (userLoc == null) {
      state = state.copyWith(errorMessage: 'Lokasi anda belum tersedia');
      return;
    }

    state = state.copyWith(isFetchingRoute: true, errorMessage: null);

    try {
      final points = await _repository.getRoute(userLoc, destination);
      state = state.copyWith(isFetchingRoute: false, routePoints: points);
    } catch (e) {
      state = state.copyWith(
        isFetchingRoute: false,
        errorMessage: e.toString(),
      );
    }
  }

  void clearRoute() {
    state = state.copyWith(routePoints: []);
  }

  void loadMore() {
    if (state.displayedCount < state.mosques.length) {
      state = state.copyWith(displayedCount: state.displayedCount + 20);
    }
  }
}

final mosqueRepositoryProvider = Provider<MosqueRepository>((ref) {
  return MosqueRepository();
});

final searchNearbyMosquesUseCaseProvider =
    Provider<SearchNearbyMosquesUseCase>((ref) {
      final repo = ref.watch(mosqueRepositoryProvider);
      return SearchNearbyMosquesUseCase(repo);
    });

final mosqueProvider = StateNotifierProvider<MosqueNotifier, MosqueState>((
  Ref ref,
) {
  final useCase = ref.watch(searchNearbyMosquesUseCaseProvider);
  final repo = ref.watch(mosqueRepositoryProvider);
  final locService = ref.watch(deviceLocationServiceProvider);
  return MosqueNotifier(useCase, repo, locService);
});
