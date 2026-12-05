import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/domain/entities/mosque.dart';
import 'package:mengaji/presentation/viewmodels/mosque_viewmodel.dart';

class NearestMosquePage extends ConsumerStatefulWidget {
  final bool isEmbedded;
  const NearestMosquePage({super.key, this.isEmbedded = false});

  @override
  ConsumerState<NearestMosquePage> createState() => _NearestMosquePageState();
}

class _NearestMosquePageState extends ConsumerState<NearestMosquePage>
    with TickerProviderStateMixin {
  late final MapController _mapController;
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  final TextEditingController _searchController = TextEditingController();
  bool _hasInitialCentered = false;
  bool _isUserCentered = false;
  bool _isNavigationMode = false;
  bool _isControlsVisible = true;
  double _currentHeading = 0.0;
  final ValueNotifier<double> _headingNotifier = ValueNotifier<double>(0.0);
  Mosque? _selectedMosque;
  StreamSubscription<CompassEvent>? _compassSubscription;
  late final MosqueNotifier _mosqueNotifier;
  bool _showArrivalPopup = false;
  bool _arrivalNotified = false;

  // Navigation Tracking State
  DateTime? _navStartTime;
  LatLng? _navStartLocation;
  bool _isFinished = false;
  bool _showSummaryPopup = false;
  String _finalDuration = '';
  String _finalDistance = '';

  @override
  void initState() {
    super.initState();
    _mosqueNotifier = ref.read(mosqueProvider.notifier);
    _mapController = MapController();
    _sheetController.addListener(_onSheetChanged);

    // Start listening to compass immediately for directional indicator
    // Gunakan ValueNotifier agar event sensor 30-60 FPS hanya me-rebuild kerucut arah, bukan seluruh FlutterMap
    _compassSubscription = FlutterCompass.events?.listen((event) {
      final heading = event.heading ?? 0;
      if (mounted) {
        _currentHeading = heading;
        _headingNotifier.value = heading;

        // Only rotate map if in navigation mode
        if (_isNavigationMode) {
          _mapController.rotate(-heading);
        }
      }
    });

    // Fetch data setelah frame pertama agar tidak blocking build awal
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notifier = ref.read<MosqueNotifier>(mosqueProvider.notifier);
      notifier.fetchNearbyMosques();
      notifier.startListeningLocation();
    });
  }

  void _onSheetChanged() {
    // Hide controls if sheet is expanded beyond approx 20%
    final isVisible = _sheetController.size <= 0.2;
    if (_isControlsVisible != isVisible) {
      setState(() {
        _isControlsVisible = isVisible;
      });
    }
  }

  void _animatedMapMove(LatLng destLocation, double destZoom) {
    // Create some variables that hold the current state of the map
    final latTween = Tween<double>(
      begin: _mapController.camera.center.latitude,
      end: destLocation.latitude,
    );
    final lngTween = Tween<double>(
      begin: _mapController.camera.center.longitude,
      end: destLocation.longitude,
    );
    final zoomTween = Tween<double>(
      begin: _mapController.camera.zoom,
      end: destZoom,
    );

    // Create a controller for the animation
    final controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    // The animation itself
    final Animation<double> animation = CurvedAnimation(
      parent: controller,
      curve: Curves.fastOutSlowIn,
    );

    controller.addListener(() {
      _mapController.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });

    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        controller.dispose();
      } else if (status == AnimationStatus.dismissed) {
        controller.dispose();
      }
    });

    controller.forward();
  }

  void _animatedMapRotation(double startRotation, double endRotation) {
    final rotationTween = Tween<double>(begin: startRotation, end: endRotation);

    final controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    final Animation<double> animation = CurvedAnimation(
      parent: controller,
      curve: Curves.fastOutSlowIn,
    );

    controller.addListener(() {
      _mapController.rotate(rotationTween.evaluate(animation));
    });

    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        controller.dispose();
      }
    });

    controller.forward();
  }

  void _recenter() {
    final state = ref.read(mosqueProvider);
    if (state.userLocation != null) {
      final hasRoute = state.routePoints.isNotEmpty;

      setState(() {
        _isUserCentered = true;
        // Navigation mode active ONLY if route is displayed
        _isNavigationMode = hasRoute;
      });

      if (_isNavigationMode) {
        // Recenter with offset if in nav mode
        const distance = Distance();
        final offsetPoint = distance.offset(
          state.userLocation!,
          100, // Offset distance
          _currentHeading,
        );
        _animatedMapMove(offsetPoint, 18.0);
        // Ensure map rotates to heading immediately or via listener
        _compassSubscription?.resume(); // Ensure subscription is active
      } else {
        // Normal focus (center)
        _animatedMapRotation(
          _mapController.camera.rotation,
          0,
        ); // Reset Rotation
        _animatedMapMove(state.userLocation!, 15.0);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lokasi anda belum ditemukan')),
      );
    }
  }

  @override
  void dispose() {
    // Stop listening is handled by Notifier dispose usually, but explicit call is safe if we want to stop when page closes but notifier stays alive (if provider is not autoDispose)
    // Assuming StateNotifierProvider keeps alive, we should probably let it run or stop it?
    // Given the user context, better to stop updates if we leave the page to save battery.
    // Safe stop using cached notifier
    _mosqueNotifier.stopListeningLocation();
    _compassSubscription?.cancel();
    _headingNotifier.dispose();
    _sheetController.removeListener(_onSheetChanged);
    _sheetController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildGlassButton({
    required IconData icon,
    required VoidCallback onPressed,
    String? tooltip,
  }) {
    // Custom Glassmorphism Button
    return SizedBox(
      width: 40,
      height: 40,
      child: Tooltip(
        message: tooltip ?? '',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onPressed,
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MosqueState mosqueState = ref.watch(mosqueProvider);

    // Get the latest mosque data (including real-time distance)
    final displayMosque = _selectedMosque != null
        ? mosqueState.mosques.firstWhere(
            (m) => m.id == _selectedMosque!.id,
            orElse: () => _selectedMosque!,
          )
        : null;

    // Listen to route changes to fit camera and search query reset
    ref.listen<MosqueState>(mosqueProvider, (previous, next) {
      if (previous?.searchQuery != next.searchQuery &&
          next.searchQuery.isEmpty &&
          _searchController.text.isNotEmpty) {
        _searchController.clear();
      }

      // Auto-center user location once
      if (!_hasInitialCentered && next.userLocation != null) {
        _hasInitialCentered = true;
        _isUserCentered = true;
        _animatedMapMove(next.userLocation!, 15.0);
      }

      // Auto-fit route
      if (previous?.routePoints != next.routePoints &&
          next.routePoints.isNotEmpty) {
        // Reset focus/nav mode when showing route overview
        _isUserCentered = false;
        _isNavigationMode = false;
        _compassSubscription?.cancel(); // Pause rotation updates

        final bounds = LatLngBounds.fromPoints(next.routePoints);
        _mapController.fitCamera(
          CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(50)),
        );
      }

      // Continuous tracking in Navigation Mode
      if (_isNavigationMode && next.userLocation != null) {
        // Calculate point "ahead" to keep user at bottom of screen
        // 100-150m ahead at Zoom 18 is a reasonable offset
        const distance = Distance();
        final targetCenter = distance.offset(
          next.userLocation!,
          100,
          _currentHeading,
        );
        _mapController.move(targetCenter, _mapController.camera.zoom);

        // Check distance to destination for arrival notification & finish
        if (_selectedMosque != null && next.userLocation != null) {
          final distanceVal = const Distance().as(
            LengthUnit.Meter,
            next.userLocation!,
            LatLng(_selectedMosque!.lat, _selectedMosque!.lng),
          );

          // FINISH Logic (< 50m)
          if (distanceVal <= 50 && !_isFinished) {
            final duration = _navStartTime != null
                ? DateTime.now().difference(_navStartTime!)
                : Duration.zero;

            final distanceTraveled = _navStartLocation != null
                ? const Distance().as(
                    LengthUnit.Meter,
                    _navStartLocation!,
                    next.userLocation!,
                  )
                : 0.0;

            setState(() {
              _isFinished = true;
              _arrivalNotified = false;
              _showArrivalPopup = false;
              _showSummaryPopup = true;
              _finalDuration = '${duration.inMinutes} menit';
              // Convert to KM if > 1000m, else Meters
              _finalDistance = distanceTraveled > 1000
                  ? '${(distanceTraveled / 1000).toStringAsFixed(1)} km'
                  : '${distanceTraveled.toStringAsFixed(0)} m';

              // Opsional: Clear route automatically upon arrival? User request "Finish Otomatis"
              // But keep map logic simple first.
              _isNavigationMode = false;
              _isUserCentered = false;
            });

            // Clear route from provider
            // We do this inside setState callback or after frame? Safe here.
            _mosqueNotifier.clearRoute();

            // Reset rotation
            _animatedMapRotation(_mapController.camera.rotation, 0);
          }
          // ARRIVAL Notification Logic (< 100m)
          else if (distanceVal <= 100 && !_arrivalNotified && !_isFinished) {
            setState(() {
              _arrivalNotified = true;
              _showArrivalPopup = true;
            });
          }
        }
      }
    });

    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    // Default Jakarta jika belum ada lokasi
    final initialCenter =
        mosqueState.userLocation ?? const LatLng(-6.2088, 106.8456);

    // Jika userLocation sudah ada di awal build (misal revisit page), set hasCentered = true
    if (mosqueState.userLocation != null && !_hasInitialCentered) {
      _hasInitialCentered = true;
      _isUserCentered = true;
      // Note: initialCenter parameter handles the first render position, so we mark as handled.
    }

    // Markers collection
    final markers = <Marker>[];

    // Marker User
    if (mosqueState.userLocation != null) {
      markers.add(
        Marker(
          point: mosqueState.userLocation!,
          width: 100,
          height: 100,
          child: (_isNavigationMode || mosqueState.routePoints.isNotEmpty)
              ? Transform.rotate(
                  // In nav mode, map rotates, so user always faces UP relative to screen.
                  // But just in case, we can lock it or give it a slight dampening if needed.
                  // For now, fixed UP icon is standard for "Head Up" display.
                  angle: 0,
                  child: const Stack(
                    alignment: Alignment.center,
                    children: [
                      // White outline (created by slightly larger white icon or shadows)
                      Icon(
                        Icons.navigation,
                        color: Colors.white,
                        size: 55, // Slightly larger for outline effect
                        shadows: [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 2,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      // Main Red Arrow
                      Icon(Icons.navigation, color: Colors.red, size: 45),
                    ],
                  ),
                )
              : Stack(
                  alignment: Alignment.center,
                  children: [
                    // Directional Beam (Shadow) - hanya widget ini yang di-rebuild saat kompas berubah
                    ValueListenableBuilder<double>(
                      valueListenable: _headingNotifier,
                      builder: (context, heading, child) {
                        return Transform.rotate(
                          angle: (heading * (math.pi / 180)),
                          child: child,
                        );
                      },
                      child: SizedBox(
                        width: 100,
                        height: 100,
                        child: CustomPaint(
                          painter: _BeamPainter(
                            color: Colors.blueAccent.withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                    ),
                    // Center dot
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.blueAccent,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 5,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      );
    }

    // Marker Masjids
    for (final mosque in mosqueState.mosques) {
      final isMusholla =
          mosque.name.toLowerCase().contains('musholla') ||
          mosque.name.toLowerCase().contains('langgar');

      markers.add(
        Marker(
          point: LatLng(mosque.lat, mosque.lng),
          width: 50, // width/height proper for Custom marker
          height: 60,
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedMosque = mosque;
              });
              _animatedMapMove(LatLng(mosque.lat, mosque.lng), 17.0);
              // Auto expand sheet to show details
              if (_sheetController.isAttached) {
                _sheetController.animateTo(
                  0.45,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                );
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.mosque_rounded,
                    color: isMusholla ? Colors.blueAccent : Colors.green,
                    size: 24,
                  ),
                ),
                // Custom arrow pointer below the circle
                ClipPath(
                  clipper: _TriangleClipper(),
                  child: Container(width: 10, height: 8, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final hasRoute = mosqueState.routePoints.isNotEmpty;
    final hasSelection = _selectedMosque != null;
    final canPop = !hasRoute && !hasSelection;

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (hasRoute) {
          _mosqueNotifier.clearRoute();
          setState(() {
            _arrivalNotified = false;
            _showArrivalPopup = false;
          });
          return;
        }
        if (hasSelection) {
          setState(() {
            _selectedMosque = null;
          });
          // Optional: slight zoom out or recenter?
          return;
        }
      },
      child: Scaffold(
        appBar: widget.isEmbedded
            ? null
            : AppBar(title: const Text('Masjid Terdekat'), centerTitle: true),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final useSidePanel = constraints.maxWidth >= 840;

            Widget buildSearchTextField() {
              return TextField(
                controller: _searchController,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: 'Cari nama masjid...',
                  hintStyle: TextStyle(
                    color: cs.onSurface.withValues(alpha: 0.6),
                  ),
                  prefixIcon: Icon(Icons.search_rounded, color: cs.primary),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear_rounded,
                            color: cs.onSurface.withValues(alpha: 0.6),
                          ),
                          onPressed: () {
                            _searchController.clear();
                            ref
                                .read(mosqueProvider.notifier)
                                .searchMosques('');
                            setState(() {});
                          },
                        )
                      : null,
                ),
                onChanged: (value) {
                  ref.read(mosqueProvider.notifier).searchMosques(value);
                  setState(() {});
                },
              );
            }

            Widget buildMosqueDetailContent({
              ScrollController? scrollController,
              required bool showHandle,
              required bool showBackButton,
            }) {
              final mosque = displayMosque!;
              return SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showHandle)
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 24),
                          decoration: BoxDecoration(
                            color: cs.outlineVariant,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    if (showBackButton)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _selectedMosque = null;
                            });
                          },
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text('Kembali ke Daftar'),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                          ),
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            mosque.name,
                            style: textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: cs.secondaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            mosque.type,
                            style: textTheme.labelMedium?.copyWith(
                              color: cs.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (mosque.address != null)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.location_on_outlined, size: 16),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              mosque.address!,
                              style: textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primaryContainer,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            '${(mosque.distance ?? 0).toStringAsFixed(0)}m',
                            style: TextStyle(
                              color: cs.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (mosque.openingHours != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: cs.tertiaryContainer,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              mosque.openingHours!,
                              style: TextStyle(
                                color: cs.onTertiaryContainer,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (mosqueState.routePoints.isEmpty)
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _navStartTime = DateTime.now();
                              _navStartLocation = mosqueState.userLocation;
                              _isFinished = false;
                              _arrivalNotified = false;
                              _showArrivalPopup = false;
                              _showSummaryPopup = false;
                            });

                            if (!useSidePanel && _sheetController.isAttached) {
                              _sheetController.animateTo(
                                0.12,
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOut,
                              );
                            }

                            ref
                                .read(mosqueProvider.notifier)
                                .fetchRoute(LatLng(mosque.lat, mosque.lng));
                          },
                          icon: const Icon(Icons.directions),
                          label: const Text('Tampilkan Rute'),
                        ),
                      ),
                    const SizedBox(height: 32),
                  ],
                ),
              );
            }

            Widget buildMosqueListView({
              ScrollController? scrollController,
              required bool showHandle,
            }) {
              final visibleCount = math.min(
                mosqueState.displayedCount,
                mosqueState.mosques.length,
              );
              final hasMore = mosqueState.mosques.length > visibleCount;
              final headerOffset = showHandle ? 1 : 0;

              return ListView.builder(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                itemCount: visibleCount + headerOffset + (hasMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (showHandle && index == 0) {
                    return Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: cs.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    );
                  }

                  final itemIndex = index - headerOffset;

                  if (hasMore && itemIndex == visibleCount) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: TextButton(
                        onPressed: () {
                          ref.read(mosqueProvider.notifier).loadMore();
                        },
                        child: const Text('Tampilkan Lebih Banyak'),
                      ),
                    );
                  }

                  final mosque = mosqueState.mosques[itemIndex];
                  final isSelected = _selectedMosque?.id == mosque.id;
                  final isMusholla =
                      mosque.name.toLowerCase().contains('musholla') ||
                      mosque.name.toLowerCase().contains('langgar');
                  return Card(
                    color: isSelected
                        ? cs.primaryContainer.withValues(alpha: 0.45)
                        : cs.surfaceContainerHighest.withValues(alpha: 0.6),
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isSelected
                            ? cs.primary
                            : cs.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                    child: ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.mosque_rounded,
                          color: isMusholla
                              ? Colors.blueAccent
                              : cs.onPrimaryContainer,
                        ),
                      ),
                      title: Text(
                        mosque.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (mosque.address != null)
                            Text(
                              mosque.address!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall,
                            ),
                          const SizedBox(height: 4),
                          Text(
                            '${(mosque.distance ?? 0).toStringAsFixed(0)} meter',
                            style: textTheme.labelSmall?.copyWith(
                              color: cs.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      onTap: () {
                        setState(() {
                          _selectedMosque = mosque;
                        });
                        _animatedMapMove(LatLng(mosque.lat, mosque.lng), 17.0);
                      },
                    ),
                  );
                },
              );
            }

            final mapControlsColumn = Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildGlassButton(
                  icon: Icons.add,
                  tooltip: 'Zoom In',
                  onPressed: () {
                    final currentZoom = _mapController.camera.zoom;
                    _animatedMapMove(
                      _mapController.camera.center,
                      currentZoom + 1,
                    );
                  },
                ),
                const SizedBox(height: 8),
                _buildGlassButton(
                  icon: Icons.remove,
                  tooltip: 'Zoom Out',
                  onPressed: () {
                    final currentZoom = _mapController.camera.zoom;
                    _animatedMapMove(
                      _mapController.camera.center,
                      currentZoom - 1,
                    );
                  },
                ),
                const SizedBox(height: 12),
                FloatingActionButton.small(
                  heroTag: 'map_control_btn',
                  onPressed: _recenter,
                  backgroundColor: _isUserCentered ? cs.primary : null,
                  foregroundColor: _isUserCentered ? cs.onPrimary : null,
                  child: Icon(
                    _isUserCentered ? Icons.gps_fixed : Icons.my_location,
                  ),
                ),
              ],
            );

            const watermarkWidget = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mengaji',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.black54,
                    fontSize: 12,
                    shadows: [Shadow(color: Colors.white, blurRadius: 2)],
                  ),
                ),
                Text(
                  'OpenStreetMap contributors',
                  style: TextStyle(
                    color: Colors.black54,
                    fontSize: 10,
                    shadows: [Shadow(color: Colors.white, blurRadius: 2)],
                  ),
                ),
              ],
            );

            final Widget mapArea = Stack(
              children: [
                // Map Layer
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: initialCenter,
                    initialZoom: 15.0,
                    onPositionChanged: (position, hasGesture) {
                      if (hasGesture) {
                        if (_isNavigationMode || _isUserCentered) {
                          setState(() {
                            _isNavigationMode = false;
                            _isUserCentered = false;
                          });
                          _compassSubscription?.cancel();
                        }

                        if (!useSidePanel &&
                            _sheetController.isAttached &&
                            _sheetController.size > 0.15) {
                          _sheetController.animateTo(
                            0.12,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          );
                        }
                      }
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.zantech.mengaji',
                    ),
                    if (mosqueState.routePoints.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: mosqueState.routePoints,
                            strokeWidth: 4.0,
                            color: Colors.blueAccent,
                          ),
                        ],
                      ),
                    MarkerLayer(markers: markers),
                  ],
                ),

                // Watermark / Attribution
                if (useSidePanel)
                  const Positioned(
                    left: 16,
                    bottom: 12,
                    child: watermarkWidget,
                  )
                else
                  AnimatedBuilder(
                    animation: _sheetController,
                    builder: (context, child) {
                      final sheetSize = !hasRoute && _sheetController.isAttached
                          ? _sheetController.size
                          : (hasRoute ? 0.0 : 0.12);
                      final sheetPixelHeight =
                          constraints.maxHeight * sheetSize;
                      return Positioned(
                        left: 16,
                        bottom: sheetPixelHeight + 8,
                        child: child!,
                      );
                    },
                    child: watermarkWidget,
                  ),

                // Active Route Banner atau Search Bar Overlay (khusus mode mobile/portrait)
                if ((hasRoute && displayMosque != null) || !useSidePanel)
                  Positioned(
                    top: 8,
                    left: 16,
                    right: 16,
                    child: (hasRoute && displayMosque != null)
                        ? Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 500),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: cs.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.1,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  displayMosque.name,
                                                  style: textTheme.titleMedium
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                ),
                                                if (displayMosque.address !=
                                                    null)
                                                  Text(
                                                    displayMosque.address!,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: textTheme.bodySmall,
                                                  ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          IconButton.filled(
                                            onPressed: () {
                                              ref
                                                  .read(mosqueProvider.notifier)
                                                  .clearRoute();
                                              setState(() {
                                                _isNavigationMode = false;
                                                _isUserCentered = false;
                                                _arrivalNotified = false;
                                                _showArrivalPopup = false;
                                              });
                                              _animatedMapRotation(
                                                _mapController.camera.rotation,
                                                0,
                                              );
                                            },
                                            style: IconButton.styleFrom(
                                              backgroundColor: cs.error,
                                              foregroundColor: cs.onError,
                                            ),
                                            icon: const Icon(Icons.close),
                                            tooltip: 'Hentikan Navigasi',
                                          ),
                                        ],
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        child: Divider(height: 1),
                                      ),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.directions_walk_rounded,
                                            size: 16,
                                            color: cs.primary,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${(displayMosque.distance ?? 0).toStringAsFixed(0)} meter',
                                            style: textTheme.bodyMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: cs.primary,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: BackdropFilter(
                                  filter: ui.ImageFilter.blur(
                                    sigmaX: 10,
                                    sigmaY: 10,
                                  ),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Theme.of(
                                        context,
                                      ).cardColor.withValues(alpha: 0.72),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: cs.onSurface.withValues(
                                          alpha: 0.1,
                                        ),
                                        width: 1,
                                      ),
                                    ),
                                    child: buildSearchTextField(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),

                // Map Controls: selalu terlihat di mode Side Panel, dinamis di atas Sheet pada mode Portrait
                if (useSidePanel)
                  Positioned(right: 16, bottom: 20, child: mapControlsColumn)
                else
                  AnimatedBuilder(
                    animation: _sheetController,
                    builder: (context, child) {
                      final sheetSize = !hasRoute && _sheetController.isAttached
                          ? _sheetController.size
                          : (hasRoute ? 0.0 : 0.12);
                      final sheetPixelHeight =
                          constraints.maxHeight * sheetSize;
                      return Positioned(
                        right: 16,
                        bottom: sheetPixelHeight + 16,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 200),
                          opacity: _isControlsVisible ? 1.0 : 0.0,
                          child: IgnorePointer(
                            ignoring: !_isControlsVisible,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: mapControlsColumn,
                  ),

                // Loading & Error Overlay
                if (mosqueState.isLoading)
                  Container(
                    color: Colors.black.withValues(alpha: 0.4),
                    child: const _LoadingRadarWidget(),
                  ),

                if (mosqueState.isFetchingRoute)
                  Container(
                    color: Colors.black.withValues(alpha: 0.3),
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 16),
                          Text(
                            'Sedang memuat rute...',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (mosqueState.errorMessage != null)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Card(
                        margin: const EdgeInsets.all(16),
                        color: cs.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Terjadi Kesalahan',
                                style: textTheme.titleMedium?.copyWith(
                                  color: cs.onErrorContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                mosqueState.errorMessage!,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: cs.onErrorContainer),
                              ),
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed: () => ref
                                    .read<MosqueNotifier>(
                                      mosqueProvider.notifier,
                                    )
                                    .fetchNearbyMosques(),
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // Bottom Sheet khusus layar < 840dp (sembunyi jika rute aktif)
                if (!useSidePanel)
                  Visibility(
                    visible: !hasRoute,
                    maintainState: true,
                    child: DraggableScrollableSheet(
                      controller: _sheetController,
                      snap: true,
                      snapSizes: const [0.12, 0.45, 0.9],
                      initialChildSize: 0.45,
                      minChildSize: 0.12,
                      maxChildSize: 0.9,
                      builder: (context, scrollController) {
                        return Container(
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(24),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 10,
                                offset: const Offset(0, -2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: LayoutTokens.maxBottomSheetWidth,
                              ),
                              child: displayMosque != null
                                  ? buildMosqueDetailContent(
                                      scrollController: scrollController,
                                      showHandle: true,
                                      showBackButton: false,
                                    )
                                  : buildMosqueListView(
                                      scrollController: scrollController,
                                      showHandle: true,
                                    ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                // Arrival Popup — aman dari overflow pada semua tinggi layar
                if (_showArrivalPopup)
                  Positioned.fill(
                    child: SafeArea(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.elasticOut,
                            builder: (context, value, child) {
                              return Transform.scale(
                                scale: value,
                                child: Opacity(
                                  opacity: value.clamp(0.0, 1.0),
                                  child: child,
                                ),
                              );
                            },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: Card(
                                elevation: 8,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                color: cs.primaryContainer,
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_circle_outline_rounded,
                                        size: 48,
                                        color: cs.onPrimaryContainer,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Sebentar Lagi Sampai!',
                                        textAlign: TextAlign.center,
                                        style: textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: cs.onPrimaryContainer,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Jarak tujuan kurang dari 50 meter.',
                                        textAlign: TextAlign.center,
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: cs.onPrimaryContainer
                                              .withValues(alpha: 0.8),
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      FilledButton(
                                        onPressed: () {
                                          setState(() {
                                            _showArrivalPopup = false;
                                          });
                                        },
                                        style: FilledButton.styleFrom(
                                          backgroundColor: cs.primary,
                                          foregroundColor: cs.onPrimary,
                                        ),
                                        child: const Text('Mengerti'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Summary Popup — aman dari overflow pada 7" landscape (600dp)
                if (_showSummaryPopup)
                  Positioned.fill(
                    child: SafeArea(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 600),
                            curve: Curves.elasticOut,
                            builder: (context, value, child) {
                              return Transform.scale(
                                scale: value,
                                child: Opacity(
                                  opacity: value.clamp(0.0, 1.0),
                                  child: child,
                                ),
                              );
                            },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: Card(
                                elevation: 12,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                color: cs.surface,
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: Colors.green.withValues(
                                            alpha: 0.1,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.check_circle,
                                          size: 56,
                                          color: Colors.green,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        'Alhamdulillah Sampai!',
                                        textAlign: TextAlign.center,
                                        style: textTheme.headlineSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: cs.onSurface,
                                            ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Anda telah tiba di tujuan.',
                                        textAlign: TextAlign.center,
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceEvenly,
                                        children: [
                                          _buildSummaryStat(
                                            'Waktu',
                                            _finalDuration,
                                            Icons.timer,
                                          ),
                                          Container(
                                            width: 1,
                                            height: 40,
                                            color: cs.outlineVariant,
                                          ),
                                          _buildSummaryStat(
                                            'Jarak',
                                            _finalDistance,
                                            Icons.straighten,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 24),
                                      SizedBox(
                                        width: double.infinity,
                                        child: FilledButton(
                                          onPressed: () {
                                            setState(() {
                                              _showSummaryPopup = false;
                                            });
                                          },
                                          style: FilledButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 14,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          child: const Text('Selesai'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );

            if (!useSidePanel) {
              return mapArea;
            }

            // Canonical Side Sheet Layout untuk tablet >= 840dp
            return Row(
              children: [
                SizedBox(
                  width: LayoutTokens.listPaneWidth,
                  child: Material(
                    color: cs.surface,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Container(
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(
                                alpha: 0.65,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: cs.outlineVariant.withValues(alpha: 0.5),
                              ),
                            ),
                            child: buildSearchTextField(),
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: displayMosque != null
                              ? buildMosqueDetailContent(
                                  showHandle: false,
                                  showBackButton: true,
                                )
                              : buildMosqueListView(showHandle: false),
                        ),
                      ],
                    ),
                  ),
                ),
                const VerticalDivider(thickness: 1, width: 1),
                Expanded(child: mapArea),
              ],
            );
          },
        ),

        // Arrival Notification Overlay
      ),
    );
  }

  Widget _buildSummaryStat(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 24, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _BeamPainter extends CustomPainter {
  final Color color;

  _BeamPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final path = ui.Path();
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Utilize a simpler Path for the flashlight cone
    path.moveTo(center.dx, center.dy);
    path.arcTo(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2 - (math.pi / 8), // Start -90 - 22.5 deg
      math.pi / 4, // Sweep 45 deg
      false,
    );
    path.close();

    // Use a radial gradient for the "flashlight" fade out
    final gradient = RadialGradient(
      colors: [
        color.withValues(alpha: 0.95), // Very strong start color
        color.withValues(alpha: 0.0), // Fade to transparent
      ],
      stops: const [0.2, 1.0],
    );

    final gradientPaint = Paint()
      ..shader = gradient.createShader(
        Rect.fromCircle(center: center, radius: radius),
      )
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(
        ui.BlurStyle.normal,
        4,
      ); // Soften edges

    canvas.drawPath(path, gradientPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TriangleClipper extends CustomClipper<ui.Path> {
  @override
  ui.Path getClip(Size size) {
    final path = ui.Path();
    path.moveTo(0, 0);
    path.lineTo(size.width / 2, size.height);
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<ui.Path> oldClipper) => false;
}

class _LoadingRadarWidget extends StatefulWidget {
  const _LoadingRadarWidget();

  @override
  State<_LoadingRadarWidget> createState() => _LoadingRadarWidgetState();
}

class _LoadingRadarWidgetState extends State<_LoadingRadarWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 180,
            height: 180,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Ripples
                ...List.generate(3, (index) {
                  return AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      final progress =
                          (_controller.value + (index * 0.33)) % 1.0;
                      return Opacity(
                        opacity: 1.0 - progress,
                        child: Container(
                          width: 60 + (progress * 100),
                          height: 60 + (progress * 100),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.5),
                              width: 4 * (1 - progress),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                }),
                // Center Icon
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.3),
                        blurRadius: 15,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.mosque_rounded,
                    size: 40,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          const _TypingText(
            'Mencari Masjid Terdekat...',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
              shadows: [
                Shadow(
                  blurRadius: 4,
                  color: Colors.black,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingText extends StatefulWidget {
  final String text;
  final TextStyle? style;

  const _TypingText(this.text, {this.style});

  @override
  State<_TypingText> createState() => _TypingTextState();
}

class _TypingTextState extends State<_TypingText> {
  String _displayedText = '';

  @override
  void initState() {
    super.initState();
    _startTypingLoop();
  }

  void _startTypingLoop() async {
    while (mounted) {
      // Reset text
      setState(() {
        _displayedText = '';
      });

      // Typing effect
      for (int i = 1; i <= widget.text.length; i++) {
        if (!mounted) return;
        setState(() {
          _displayedText = widget.text.substring(0, i);
        });
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }

      // Pause at full text
      if (!mounted) return;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Text(_displayedText, style: widget.style);
  }
}
