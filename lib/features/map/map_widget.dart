import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/features/meter/meter_provider.dart';
import 'package:biyahe_meter/services/map_cache_service.dart';

/// OpenStreetMap's own colours are loud, so the tiles are quieted on the phone:
/// cool light greys by day, charcoal navy at night. The route keeps the blue.
abstract final class _MapTone {
  static const _r = 0.2126, _g = 0.7152, _b = 0.0722;

  /// Lighter and softer, with a little of the colour left so parks and water
  /// still tell apart.
  static const day = ColorFilter.matrix([
    _r * .56 + .16, _g * .56, _b * .56, 0, 70, //
    _r * .56, _g * .56 + .16, _b * .56, 0, 73, //
    _r * .56, _g * .56, _b * .56 + .16, 0, 78, //
    0, 0, 0, 1, 0,
  ]);

  /// Light areas go dark and dark lettering goes light; water leans blue.
  static const night = ColorFilter.matrix([
    -_r * .56, -_g * .56, -_b * .56, 0, 153, //
    -_r * .56, -_g * .56, -_b * .56, 0, 159, //
    -_r * .56 - .12, -_g * .56, -_b * .56 + .12, 0, 174, //
    0, 0, 0, 1, 0,
  ]);
}

class MapWidget extends StatefulWidget {
  /// Height of whatever covers the bottom of the map (the fare sheet).
  final double bottomInset;

  const MapWidget({super.key, required this.bottomInset});

  @override
  State<MapWidget> createState() => _MapWidgetState();
}

class _MapWidgetState extends State<MapWidget> with TickerProviderStateMixin {
  // Default center: Manila, Philippines
  static const LatLng _defaultCenter = LatLng(14.5995, 120.9842);

  final MapController _mapController = MapController();
  MeterProvider? _meterProvider;

  /// Whether the map should automatically pan to follow the user.
  bool _isFollowing = true;

  AnimationController? _cameraAnimationController;

  /// Location fetched once on startup (before a trip begins).
  LatLng? _initialPosition;

  @override
  void initState() {
    super.initState();
    _fetchInitialPosition();

    // Attach provider listener after the first frame so context is ready.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _meterProvider = context.read<MeterProvider>();
      _meterProvider!.addListener(_onPositionUpdate);
    });
  }

  @override
  void dispose() {
    _meterProvider?.removeListener(_onPositionUpdate);
    _cameraAnimationController?.dispose();
    super.dispose();
  }

  /// Silently get device location so the map starts centered on the user.
  Future<void> _fetchInitialPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }
      if (permission == LocationPermission.deniedForever) return;

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;
      final latlng = LatLng(pos.latitude, pos.longitude);
      setState(() => _initialPosition = latlng);

      if (_isFollowing) {
        _mapController.move(
          LatLng(latlng.latitude - _latOffsetForPanel(15.0), latlng.longitude),
          15.0,
        );
      }
    } catch (_) {
      // Location unavailable — map stays at default center.
    }
  }

  /// Returns a latitude delta (degrees) to shift the camera centre south so
  /// the GPS dot appears in the visible map area above the bottom dashboard sheet.
  double _latOffsetForPanel(double zoom) {
    const pixelShift = 140.0;
    final metersPerPixel =
        40075016.686 / (256.0 * (1 << zoom.round().clamp(1, 22)));
    return (pixelShift * metersPerPixel) / 111111.0;
  }

  /// Called whenever MeterProvider notifies — pans the map if following.
  void _onPositionUpdate() {
    if (!mounted) return;
    final pos = context.read<MeterProvider>().currentPosition;
    if (pos != null && _isFollowing) {
      final zoom = _mapController.camera.zoom;
      _mapController.move(
        LatLng(pos.latitude - _latOffsetForPanel(zoom), pos.longitude),
        zoom,
      );
    }
  }

  void _animateMapMove(LatLng target, double targetZoom) {
    _cameraAnimationController?.dispose();
    final startCenter = _mapController.camera.center;
    final startZoom = _mapController.camera.zoom;

    final latTween = Tween<double>(
      begin: startCenter.latitude,
      end: target.latitude,
    );
    final lngTween = Tween<double>(
      begin: startCenter.longitude,
      end: target.longitude,
    );
    final zoomTween = Tween<double>(begin: startZoom, end: targetZoom);

    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _cameraAnimationController = controller;

    final animation = CurvedAnimation(
      parent: controller,
      curve: Curves.easeOutCubic,
    );

    controller.addListener(() {
      if (!mounted) return;
      _mapController.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });

    controller.forward();
  }

  /// Re-enable auto-follow and snap smoothly back to current location.
  void _recenter() {
    final pos =
        context.read<MeterProvider>().currentPosition ??
        _initialPosition ??
        _defaultCenter;
    setState(() => _isFollowing = true);
    const zoom = 15.0;
    final target = LatLng(
      pos.latitude - _latOffsetForPanel(zoom),
      pos.longitude,
    );
    _animateMapMove(target, zoom);
  }

  @override
  Widget build(BuildContext context) {
    final meter = context.watch<MeterProvider>();
    final isDark = AppTheme.isDark(context);
    final mapCache = context.watch<MapCacheService>();
    final markerPosition = meter.currentPosition ?? _initialPosition;
    final initialCenter =
        _initialPosition ?? meter.currentPosition ?? _defaultCenter;
    final blue = isDark ? AppTheme.road : const Color(0xFF1F6FD6);
    final casing = isDark ? AppTheme.navy : Colors.white;

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: 15.0,
              minZoom: 3.0,
              maxZoom: 19.0,
              backgroundColor: isDark
                  ? const Color(0xFF141A27)
                  : const Color(0xFFF1F3F6),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture && _isFollowing) {
                  setState(() => _isFollowing = false);
                }
              },
            ),
            children: [
              // OpenStreetMap tiles only (Esri tiles need an ArcGIS licence).
              // shortcut: OSM's public tile servers allow only light use per
              // https://operations.osmfoundation.org/policies/tiles/ — move to
              // Apple Maps (planned) or a keyed provider before heavy traffic.
              ColorFiltered(
                colorFilter: isDark ? _MapTone.night : _MapTone.day,
                child: TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'ph.biyahemeter.app',
                  maxZoom: 19,
                  panBuffer: 1,
                  keepBuffer: 3,
                  tileProvider: mapCache.createTileProvider(),
                ),
              ),

              if (meter.routePoints.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: meter.routePoints,
                      strokeWidth: 6,
                      gradientColors: [
                        isDark
                            ? const Color(0xFF2E63BE)
                            : AppTheme.accentOf(context),
                        isDark ? AppTheme.cyan : AppTheme.road,
                      ],
                      borderStrokeWidth: 3,
                      borderColor: casing,
                    ),
                  ],
                ),

              // Where the trip started.
              if (meter.routePoints.length >= 2)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: meter.routePoints.first,
                      width: 18,
                      height: 18,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: casing,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF5B8BE0)
                                : AppTheme.accentOf(context),
                            width: 4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

              if (markerPosition != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: markerPosition,
                      width: 64,
                      height: 64,
                      child: _GpsPuck(
                        live: meter.isRunning,
                        blue: blue,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),

        // Credit required by the OpenStreetMap licence (ODbL), kept in view
        // just above the sheet.
        Positioned(
          left: 0,
          bottom: widget.bottomInset,
          child: Semantics(
            link: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => launchUrl(
                Uri.parse('https://www.openstreetmap.org/copyright'),
                mode: LaunchMode.externalApplication,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 9),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppTheme.cardOf(context).withValues(alpha: 0.80),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                    child: Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.15,
                        color: AppTheme.mutedOf(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),

        // Only when you've moved the map away.
        Positioned(
          right: 14,
          bottom: widget.bottomInset + 14,
          child: AnimatedSwitcher(
            duration: AppTheme.motion(
              context,
              const Duration(milliseconds: 160),
            ),
            child: _isFollowing
                ? const SizedBox.shrink()
                : RoundKey(
                    icon: CupertinoIcons.location_fill,
                    tooltip: 'Back to my location',
                    onPressed: _recenter,
                  ),
          ),
        ),
      ],
    );
  }
}

/// You are here. Rings out once every two seconds while a trip is measured.
class _GpsPuck extends StatefulWidget {
  final bool live;
  final Color blue;

  const _GpsPuck({required this.live, required this.blue});

  @override
  State<_GpsPuck> createState() => _GpsPuckState();
}

class _GpsPuckState extends State<_GpsPuck>
    with SingleTickerProviderStateMixin {
  late final _ping = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_GpsPuck old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.live && !MediaQuery.disableAnimationsOf(context)) {
      if (!_ping.isAnimating) _ping.repeat();
    } else {
      _ping
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _ping.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _PuckPainter(_ping, widget.blue)),
  );
}

class _PuckPainter extends CustomPainter {
  _PuckPainter(this.ping, this.blue) : super(repaint: ping);

  final Animation<double> ping;
  final Color blue;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final t = ping.value;
    if (t > 0) {
      final fade = 1 - Curves.easeIn.transform(t);
      canvas.drawCircle(
        c,
        11 + 21 * Curves.easeOut.transform(t),
        Paint()..color = blue.withValues(alpha: 0.30 * fade),
      );
    }
    canvas
      ..drawCircle(
        c.translate(0, 1.5),
        12,
        Paint()
          ..color = AppTheme.navy.withValues(alpha: 0.28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawCircle(c, 11, Paint()..color = Colors.white)
      ..drawCircle(c, 7.5, Paint()..color = blue);
  }

  @override
  bool shouldRepaint(_PuckPainter old) => old.blue != blue;
}
