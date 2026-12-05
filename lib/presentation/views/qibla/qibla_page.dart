import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/presentation/viewmodels/qibla_viewmodel.dart';

class QiblaPage extends ConsumerStatefulWidget {
  const QiblaPage({super.key});

  @override
  ConsumerState<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends ConsumerState<QiblaPage> {
  bool _isLocked = false;
  double? _lockedAngle;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final qiblaInfoAsync = ref.watch(qiblaInfoProvider);
    final headingAsync = ref.watch(qiblaHeadingProvider);

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const SizedBox(height: 12),
          qiblaInfoAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: CircularProgressIndicator(),
            ),
            error: (Object err, StackTrace stack) {
              final String message = err.toString();
              final bool isLocationError = message.contains(
                'Tidak dapat mengakses lokasi perangkat',
              );
              final String title = isLocationError
                  ? 'Lokasi belum diaktifkan'
                  : 'Gagal memuat data kiblat';
              final String description = isLocationError
                  ? 'Fitur lokasi di perangkat belum diaktifkan atau izin lokasi belum diberikan. Aktifkan terlebih dahulu untuk mengakses fitur Arah Kiblat.'
                  : 'Gagal memuat data kiblat.\n$message';

              return Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isLocationError
                              ? Icons.location_off_outlined
                              : Icons.error_outline,
                          size: 40,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          description,
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
            data: (qiblaInfo) {
              final String distanceText = _formatDistance(qiblaInfo.distanceKm);
              final String accuracyText = _formatAccuracy(
                qiblaInfo.locationAccuracyMeters,
              );
              final String locationText =
                  qiblaInfo.cityName ?? 'Lokasi tidak diketahui';

              final double? rawHeading = headingAsync.asData?.value;
              final double effectiveHeading = rawHeading ?? 0;
              final double qiblaAngle = _computeRelativeAngle(
                qiblaInfo.bearing,
                effectiveHeading,
              );
              final double displayAngle = _isLocked && _lockedAngle != null
                  ? _lockedAngle!
                  : qiblaAngle;
              final String bearingText =
                  '${qiblaInfo.bearing.toStringAsFixed(0)}°';
              final double deviation = displayAngle > 180
                  ? 360 - displayAngle
                  : displayAngle;
              final bool isAligned = deviation <= 5;

              return Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final useSplit =
                        constraints.maxWidth >= 700 &&
                        (constraints.maxHeight < 760 ||
                            constraints.maxWidth >= 840);

                    final infoWidget = Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: useSplit
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Text(
                          distanceText,
                          textAlign: useSplit
                              ? TextAlign.start
                              : TextAlign.center,
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Akurasi: $accuracyText',
                          style: textTheme.bodyMedium?.copyWith(
                            color: cs.onSurface.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: useSplit
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 18,
                              color: cs.onSurface.withValues(alpha: 0.8),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                locationText,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: cs.onSurface.withValues(alpha: 0.8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );

                    final lockButton = SizedBox(
                      width: 210,
                      height: 44,
                      child: FilledButton.tonal(
                        onPressed: () {
                          setState(() {
                            if (_isLocked) {
                              _isLocked = false;
                              _lockedAngle = null;
                            } else {
                              _isLocked = true;
                              _lockedAngle = qiblaAngle;
                            }
                          });
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_isLocked ? Icons.lock : Icons.lock_open),
                            const SizedBox(width: 8),
                            Text(
                              _isLocked ? 'Buka Kunci Arah' : 'Kunci Arah',
                            ),
                          ],
                        ),
                      ),
                    );

                    if (useSplit) {
                      final double compassDiameter = math
                          .min(
                            constraints.maxWidth * 0.46,
                            constraints.maxHeight - 32,
                          )
                          .clamp(210.0, 390.0);

                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 920),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        infoWidget,
                                        const SizedBox(height: 16),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isAligned
                                                ? cs.primaryContainer
                                                : cs.surfaceContainerHighest,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            isAligned
                                                ? 'Arah sudah tepat ke Kiblat ($bearingText)'
                                                : 'Sudut Kiblat: $bearingText • Deviasi ${deviation.toStringAsFixed(1)}°',
                                            style: textTheme.labelLarge
                                                ?.copyWith(
                                                  color: isAligned
                                                      ? cs.onPrimaryContainer
                                                      : cs.onSurfaceVariant,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        lockButton,
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 24),
                                Expanded(
                                  flex: 6,
                                  child: Center(
                                    child: SizedBox.square(
                                      dimension: compassDiameter,
                                      child: _QiblaCompass(
                                        angle: displayAngle,
                                        bearingText: bearingText,
                                        isAligned: isAligned,
                                        deviationDeg: deviation,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    final double compassDiameter = math
                        .min(
                          constraints.maxWidth * 0.82,
                          constraints.maxHeight - 200,
                        )
                        .clamp(190.0, 380.0);

                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: math.max(0, constraints.maxHeight - 24),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            infoWidget,
                            const SizedBox(height: 16),
                            SizedBox.square(
                              dimension: compassDiameter,
                              child: _QiblaCompass(
                                angle: displayAngle,
                                bearingText: bearingText,
                                isAligned: isAligned,
                                deviationDeg: deviation,
                              ),
                            ),
                            const SizedBox(height: 16),
                            lockButton,
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _formatDistance(double distanceKm) {
    final NumberFormat formatter = NumberFormat('#,##0', 'id_ID');
    return '${formatter.format(distanceKm)} km ke Ka\'bah';
  }

  String _formatAccuracy(double? accuracyMeters) {
    if (accuracyMeters == null) {
      return 'Tidak diketahui';
    }
    if (accuracyMeters <= 30) {
      return 'Tinggi';
    }
    if (accuracyMeters <= 120) {
      return 'Sedang';
    }
    return 'Rendah';
  }

  double _computeRelativeAngle(double bearing, double heading) {
    final double angle = bearing - heading;
    final double normalized = (angle + 360) % 360;
    return normalized;
  }
}

class _QiblaCompass extends StatelessWidget {
  const _QiblaCompass({
    required this.angle,
    required this.bearingText,
    required this.isAligned,
    required this.deviationDeg,
  });

  final double angle;
  final String bearingText;
  final bool isAligned;
  final double deviationDeg;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      // Ruang ekstra di sisi atas agar bintang penanda Utara tidak keluar batas kotak
      padding: const EdgeInsets.fromLTRB(12, 24, 12, 12),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(
                colors: [
                  cs.primary.withValues(alpha: 0.18),
                  cs.primary.withValues(alpha: 0.02),
                  cs.primary.withValues(alpha: 0.18),
                ],
              ),
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
            margin: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cs.surface,
              boxShadow: [
                BoxShadow(
                  color: cs.primary.withValues(alpha: isAligned ? 0.30 : 0.16),
                  blurRadius: isAligned ? 26 : 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
          ),
          for (int i = 0; i < 360; i += 30)
            Transform.rotate(
              angle: i * math.pi / 180,
              child: Align(
                alignment: Alignment.topCenter,
                child: Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 2,
                  height: 10,
                  decoration: BoxDecoration(
                    color: cs.outlineVariant.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          Positioned(
            top: -10,
            child: AnimatedScale(
              scale: isAligned ? 1.2 : 1.0,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    Icons.star,
                    size: 57,
                    color: cs.primary.withValues(alpha: 0.22),
                  ),
                  Icon(Icons.star, size: 47, color: cs.primary),
                  Text(
                    'U',
                    style: textTheme.labelMedium?.copyWith(
                      color: cs.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 8,
            child: Text(
              'S',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Positioned(
            left: 8,
            child: Text(
              'B',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Positioned(
            right: 8,
            child: Text(
              'T',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          _ContinuousCompassNeedle(
            angle: angle,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.navigation, size: 48, color: cs.primary),
                const SizedBox(height: 4),
                Text(
                  isAligned
                      ? 'Tepat kiblat'
                      : '${deviationDeg.toStringAsFixed(1)}°',
                  style: textTheme.labelSmall?.copyWith(
                    color: cs.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Widget untuk merotasi jarum kompas secara kontinu dengan memilih jalur terpendek,
/// sehingga tidak terjadi efek berputar balik 358° ketika melewati batas 0°/360°.
class _ContinuousCompassNeedle extends StatefulWidget {
  final double angle;
  final Widget child;
  final Duration duration;
  final Curve curve;

  const _ContinuousCompassNeedle({
    required this.angle,
    required this.child,
    this.duration = const Duration(milliseconds: 300),
    this.curve = Curves.easeOutCubic,
  });

  @override
  State<_ContinuousCompassNeedle> createState() =>
      _ContinuousCompassNeedleState();
}

class _ContinuousCompassNeedleState extends State<_ContinuousCompassNeedle> {
  double _turns = 0;
  double? _previousAngle;

  @override
  void initState() {
    super.initState();
    _turns = widget.angle / 360;
    _previousAngle = widget.angle;
  }

  @override
  void didUpdateWidget(covariant _ContinuousCompassNeedle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_previousAngle != null) {
      double diff = widget.angle - _previousAngle!;
      // Normalisasi selisih lintasan ke rentang [-180, 180] derajat
      if (diff > 180) {
        diff -= 360;
      } else if (diff < -180) {
        diff += 360;
      }
      _turns += diff / 360;
    } else {
      _turns = widget.angle / 360;
    }
    _previousAngle = widget.angle;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedRotation(
      turns: _turns,
      duration: widget.duration,
      curve: widget.curve,
      child: widget.child,
    );
  }
}
