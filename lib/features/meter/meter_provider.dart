import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hive/hive.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/utils/trip_calculator.dart';
import 'package:biyahe_meter/features/fare/fare_matrix_provider.dart';

/// Why a trip couldn't start; null from startTrip/resumeTrip means it did.
enum TripBlocker { locationOff, permissionDenied, permissionDeniedForever }

class MeterProvider extends ChangeNotifier {
  // Trip state
  bool _isRunning = false;
  double _distanceKm = 0.0;
  double _waitingMinutes = 0.0;
  double _currentSpeed = 0.0;
  double _totalFare = FarePreset.byId(FarePresetId.regularTaxi).flagdown;
  LatLng? _currentPosition;
  LatLng? _lastPosition;
  DateTime? _lastPositionAt; // when [_lastPosition] was set
  DateTime? _lastFixAt; // any reliable fix, moving or not
  final List<LatLng> _routePoints = [];
  DateTime? _lastUpdateTime;
  DateTime? _tripStartedAt;
  DateTime? _tripEndedAt;
  // One id per trip, so stopping, resuming and stopping again updates the
  // same history entry instead of counting the fare twice.
  String? _tripId;
  LatLng? _tripStartPosition;
  FareBreakdown? _lastBreakdown;

  // User-configurable values
  double _kmPerLiter = 12.0;
  double _gasPricePerLiter = 62.50;
  double _baseFare = FarePreset.byId(FarePresetId.regularTaxi).flagdown;

  // Fare matrix coupling (set from UI / main)
  FarePreset _activePreset = FarePreset.byId(FarePresetId.regularTaxi);
  bool _discountEnabled = false;

  // Battery optimization — adaptive GPS distance filter
  bool _batterySaver = true;
  int _distanceFilterMeters = 0;

  StreamSubscription<Position>? _positionStream;
  Timer? _waitingTimer;
  Timer? _snapshotTimer;

  // Survives app restarts; null until [restoreFrom] (e.g. in tests).
  Box<dynamic>? _store;
  static const _settingsKey = 'meter_settings';
  static const _tripKey = 'meter_trip';
  @visibleForTesting
  static Duration snapshotInterval = const Duration(seconds: 5);

  // Getters
  bool get isRunning => _isRunning;
  String? get tripId => _tripId;
  double get distanceKm => _distanceKm;
  double get waitingMinutes => _waitingMinutes;
  double get currentSpeed => _currentSpeed;
  double get totalFare => _totalFare;
  double get kmPerLiter => _kmPerLiter;
  double get gasPricePerLiter => _gasPricePerLiter;
  double get baseFare => _baseFare;
  LatLng? get currentPosition => _currentPosition;
  List<LatLng> get routePoints => List.unmodifiable(_routePoints);
  DateTime? get lastUpdateTime => _lastUpdateTime;
  DateTime? get tripStartedAt => _tripStartedAt;
  DateTime? get tripEndedAt => _tripEndedAt;
  LatLng? get tripStartPosition => _tripStartPosition;
  FareBreakdown? get lastBreakdown => _lastBreakdown;
  FarePreset get activePreset => _activePreset;

  /// What a kilometre costs right now, in pesos.
  double get ratePerKm => _activePreset.isFuelBased
      ? (_kmPerLiter > 0 ? _gasPricePerLiter / _kmPerLiter : 0)
      : _activePreset.ratePerKm;
  bool get discountEnabled => _discountEnabled;
  bool get batterySaver => _batterySaver;
  bool get canResumeTrip =>
      !_isRunning && (_distanceKm > 0 || _waitingMinutes > 0 || _routePoints.isNotEmpty);

  Duration? get tripDuration {
    if (_tripStartedAt == null) return null;
    final end = _isRunning
        ? DateTime.now()
        : (_tripEndedAt ?? DateTime.now());
    return end.difference(_tripStartedAt!);
  }

  double get averageSpeedKmh {
    final d = tripDuration;
    if (d == null || d.inSeconds <= 0) return 0;
    return _distanceKm / (d.inSeconds / 3600.0);
  }

  set kmPerLiter(double value) {
    if (value > 0) {
      _kmPerLiter = value;
      _recalculateFare();
      _saveSettings();
      notifyListeners();
    }
  }

  set gasPricePerLiter(double value) {
    if (value > 0) {
      _gasPricePerLiter = value;
      _recalculateFare();
      _saveSettings();
      notifyListeners();
    }
  }

  set baseFare(double value) {
    if (value >= 0) {
      _baseFare = value;
      _recalculateFare();
      _saveSettings();
      notifyListeners();
    }
  }

  void setBatterySaver(bool value) {
    if (_batterySaver == value) return;
    _batterySaver = value;
    if (_isRunning) {
      unawaited(_restartTrackingStream());
    }
    _saveSettings();
    notifyListeners();
  }

  /// Sync fare matrix settings from [FareMatrixProvider] without owning it.
  void applyFareMatrix(FareMatrixProvider matrix) {
    // Only a new preset resets the base fare; otherwise a custom one would be
    // lost on every app start and every discount toggle.
    if (_activePreset.id != matrix.activePreset.id) {
      _baseFare = matrix.activePreset.flagdown;
    }
    _activePreset = matrix.activePreset;
    _discountEnabled = matrix.discountEnabled;
    _recalculateFare();
    _saveSettings();
    notifyListeners();
  }

  /// Loads saved settings and any trip that was running when the app died,
  /// then keeps [store] up to date. A restored trip comes back paused
  /// ([canResumeTrip]) so the user resumes it explicitly.
  void restoreFrom(Box<dynamic> store) {
    _store = store;
    final settings = store.get(_settingsKey);
    if (settings is Map) {
      double? num_(String k) => (settings[k] as num?)?.toDouble();
      _kmPerLiter = num_('kmPerLiter') ?? _kmPerLiter;
      _gasPricePerLiter = num_('gasPricePerLiter') ?? _gasPricePerLiter;
      final presetId =
          FarePresetId.values.asNameMap()[settings['presetId'] as String?];
      if (presetId != null) _activePreset = FarePreset.byId(presetId);
      final sameRates = settings['ratesVersion'] == FarePreset.ratesVersion;
      _baseFare =
          (sameRates ? num_('baseFare') : null) ?? _activePreset.flagdown;
      _discountEnabled = settings['discountEnabled'] as bool? ?? false;
      _batterySaver = settings['batterySaver'] as bool? ?? true;
    }

    final trip = store.get(_tripKey);
    if (trip is Map && trip['isRunning'] == true) {
      _tripId = trip['id'] as String? ?? const Uuid().v4();
      LatLng? point(String lat, String lng) => trip[lat] is num
          ? LatLng((trip[lat] as num).toDouble(), (trip[lng] as num).toDouble())
          : null;
      _distanceKm = (trip['distanceKm'] as num?)?.toDouble() ?? 0;
      _waitingMinutes = (trip['waitingMinutes'] as num?)?.toDouble() ?? 0;
      final startedMs = trip['tripStartedAt'] as int?;
      _tripStartedAt = startedMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(startedMs);
      final route = (trip['route'] as List?)?.cast<num>() ?? const <num>[];
      _routePoints
        ..clear()
        ..addAll([
          for (var i = 0; i + 1 < route.length; i += 2)
            LatLng(route[i].toDouble(), route[i + 1].toDouble()),
        ]);
      _lastPosition = point('lastLat', 'lastLng');
      _currentPosition = _lastPosition;
      _tripStartPosition = point('startLat', 'startLng');
    }
    _recalculateFare();
    notifyListeners();
  }

  void _saveSettings() {
    _store?.put(_settingsKey, {
      'kmPerLiter': _kmPerLiter,
      'gasPricePerLiter': _gasPricePerLiter,
      'baseFare': _baseFare,
      'ratesVersion': FarePreset.ratesVersion,
      'presetId': _activePreset.id.name,
      'discountEnabled': _discountEnabled,
      'batterySaver': _batterySaver,
    });
  }

  void _saveTrip() {
    _store?.put(_tripKey, {
      'id': _tripId,
      'isRunning': _isRunning,
      'distanceKm': _distanceKm,
      'waitingMinutes': _waitingMinutes,
      'tripStartedAt': _tripStartedAt?.millisecondsSinceEpoch,
      // Flat [lat, lng, ...] keeps the snapshot small for long trips.
      'route': [for (final p in _routePoints) ...[p.latitude, p.longitude]],
      'lastLat': _lastPosition?.latitude,
      'lastLng': _lastPosition?.longitude,
      'startLat': _tripStartPosition?.latitude,
      'startLng': _tripStartPosition?.longitude,
    });
  }

  Future<TripBlocker?> _checkLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return TripBlocker.locationOff;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return switch (permission) {
      LocationPermission.denied => TripBlocker.permissionDenied,
      LocationPermission.deniedForever => TripBlocker.permissionDeniedForever,
      _ => null,
    };
  }

  Future<TripBlocker?> startTrip() async {
    if (_isRunning) return null;

    final blocker = await _checkLocation();
    if (blocker != null) return blocker;
    // A second tap while the permission prompt was up.
    if (_isRunning) return null;

    _isRunning = true;
    _distanceKm = 0.0;
    _waitingMinutes = 0.0;
    _currentSpeed = 0.0;
    _routePoints.clear();
    _lastPosition = null;
    _lastPositionAt = null;
    _lastFixAt = null;
    _tripId = const Uuid().v4();
    _recalculateFare();
    _tripStartedAt = DateTime.now();
    _tripEndedAt = null;
    _tripStartPosition = null;
    _distanceFilterMeters = 0;
    WakelockPlus.enable().ignore();
    notifyListeners();

    await _beginTracking();
    return null;
  }

  Future<TripBlocker?> resumeTrip() async {
    if (_isRunning) return null;

    final blocker = await _checkLocation();
    if (blocker != null) return blocker;
    if (_isRunning) return null;

    _isRunning = true;
    _tripEndedAt = null;
    WakelockPlus.enable().ignore();
    notifyListeners();

    await _beginTracking();
    return null;
  }

  Future<void> _beginTracking() async {
    _positionStream?.cancel();
    _waitingTimer?.cancel();

    // Prime the tracker immediately so the map marker/fare card updates
    // before the stream's first periodic event arrives.
    try {
      final initialPosition = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!_isRunning) return; // stopped while waiting for the fix
      _onPositionUpdate(initialPosition);
    } catch (_) {}
    if (!_isRunning) return;

    await _restartTrackingStream();

    // Waiting timer — checks every 15 seconds if speed is below threshold
    _waitingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_currentSpeed < TripCalculator.waitingSpeedThreshold && _isRunning) {
        _waitingMinutes += 0.25;
        _recalculateFare();
        notifyListeners();
      }
    });

    _snapshotTimer?.cancel();
    _snapshotTimer = Timer.periodic(snapshotInterval, (_) => _saveTrip());
  }

  Future<void> _restartTrackingStream() async {
    await _positionStream?.cancel();
    final filter = _batterySaver ? _distanceFilterMeters : 0;
    final locationSettings = _trackingSettings(filter);

    _positionStream =
        Geolocator.getPositionStream(locationSettings: locationSettings)
            .listen((position) {
      if (!_isRunning) return;
      _onPositionUpdate(position);
    });
  }

  /// Keeps the stream alive with the screen off: an Android location
  /// foreground service, iOS background updates (blue status-bar pill).
  static LocationSettings _trackingSettings(int distanceFilter) {
    if (kIsWeb) {
      return LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilter,
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: distanceFilter,
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Trip in progress',
            notificationText: 'Biyahe Meter is measuring your trip.',
            notificationChannelName: 'Trip in progress',
            // Partial CPU wake lock so the waiting-time timer keeps ticking.
            enableWakeLock: true,
            setOngoing: true,
          ),
        );
      case TargetPlatform.iOS:
        return AppleSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: distanceFilter,
          activityType: ActivityType.automotiveNavigation,
          pauseLocationUpdatesAutomatically: false,
          allowBackgroundLocationUpdates: true,
          showBackgroundLocationIndicator: true,
        );
      default:
        return LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: distanceFilter,
        );
    }
  }

  void _maybeAdaptGpsThrottle() {
    if (!_batterySaver || !_isRunning) return;
    final target = _currentSpeed < TripCalculator.waitingSpeedThreshold ? 5 : 0;
    if (target != _distanceFilterMeters) {
      _distanceFilterMeters = target;
      unawaited(_restartTrackingStream());
    }
  }

  /// Metres per second. Many browsers and some phones report no speed (0 or
  /// negative) even while moving, which would bill the whole ride as waiting,
  /// so then it's worked out from the distance covered.
  double _speedOf(Position p) {
    if (p.speed > 0) return p.speed;
    final from = _lastPosition, at = _lastPositionAt;
    if (from == null || at == null) return 0;
    final seconds = p.timestamp.difference(at).inMilliseconds / 1000;
    if (seconds < 1) return _currentSpeed / 3.6; // too soon to tell
    final metres = Geolocator.distanceBetween(
      from.latitude,
      from.longitude,
      p.latitude,
      p.longitude,
    );
    return metres < 5 ? 0 : (metres / seconds).clamp(0.0, 40.0);
  }

  void _onPositionUpdate(Position position) {
    // Keep UI location live even when accuracy is temporarily poor.
    // Distance accumulation remains guarded below.
    final isReliableFix = position.accuracy <= 35.0;

    _currentPosition = LatLng(position.latitude, position.longitude);
    _tripStartPosition ??= _currentPosition;
    _currentSpeed = (_speedOf(position) * 3.6).clamp(0.0, 300.0); // km/h
    _lastUpdateTime = DateTime.now();
    // Parked or stuck in traffic, GPS wanders a few metres on every fix. Adding
    // that up would charge for kilometres nobody rode, so while the car is
    // still, movement inside the fix's own error is ignored.
    final drift =
        _lastPosition != null &&
        position.speed < 1.0 &&
        Geolocator.distanceBetween(
              _lastPosition!.latitude,
              _lastPosition!.longitude,
              position.latitude,
              position.longitude,
            ) <
            position.accuracy.clamp(5.0, 35.0);
    final counts = isReliableFix && !drift;
    if (counts) {
      _routePoints.add(_currentPosition!);
    }

    if (counts && _lastPosition != null) {
      final meters = Geolocator.distanceBetween(
        _lastPosition!.latitude,
        _lastPosition!.longitude,
        _currentPosition!.latitude,
        _currentPosition!.longitude,
      );
      // Ignore GPS teleports, but keep real gaps (a tunnel, a phone that
      // slept): a jump over 500 m counts if a car could have driven it.
      final gapSeconds = _lastFixAt == null
          ? 0.0
          : position.timestamp.difference(_lastFixAt!).inMilliseconds / 1000;
      final plausible = meters / 1000 <= 120 * gapSeconds / 3600;
      if (meters.isFinite && meters > 0 && (meters < 500 || plausible)) {
        _distanceKm += meters / 1000.0;
      }
    }
    if (counts) {
      _lastPosition = _currentPosition;
      _lastPositionAt = _lastFixAt = position.timestamp;
    } else if (drift) {
      _lastFixAt = position.timestamp;
    }

    _recalculateFare();
    _maybeAdaptGpsThrottle();
    notifyListeners();
  }

  void _recalculateFare() {
    final breakdown = TripCalculator.calculateBreakdown(
      preset: _activePreset,
      distanceKm: _distanceKm,
      waitingMinutes: _waitingMinutes,
      kmPerLiter: _kmPerLiter,
      gasPricePerLiter: _gasPricePerLiter,
      customFlagdown: _baseFare,
      applyDiscount: _discountEnabled,
      discountPercent: FareMatrixProvider.discountPercent,
    );
    _lastBreakdown = breakdown;
    _totalFare = breakdown.total;
  }

  void stopTrip() {
    if (_isRunning) _tripEndedAt = DateTime.now();
    _isRunning = false;
    _currentSpeed = 0;
    _positionStream?.cancel();
    _positionStream = null;
    _waitingTimer?.cancel();
    _waitingTimer = null;
    _snapshotTimer?.cancel();
    _snapshotTimer = null;
    _saveTrip();
    WakelockPlus.disable().ignore();
    notifyListeners();
  }

  /// Clears the finished trip. The last known location stays on the map.
  void resetTrip() {
    stopTrip();
    _distanceKm = 0.0;
    _waitingMinutes = 0.0;
    _currentSpeed = 0.0;
    _routePoints.clear();
    _lastPosition = null;
    _lastPositionAt = null;
    _lastFixAt = null;
    _tripId = null;
    _tripStartedAt = null;
    _tripEndedAt = null;
    _tripStartPosition = null;
    _distanceFilterMeters = 0;
    _recalculateFare();
    _saveTrip();
    notifyListeners();
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _waitingTimer?.cancel();
    _snapshotTimer?.cancel();
    WakelockPlus.disable().ignore();
    super.dispose();
  }
}
