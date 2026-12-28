import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';
import 'package:biyahe_meter/features/meter/meter_provider.dart';

class _FakeWakelock extends WakelockPlusPlatformInterface {
  @override
  Future<void> toggle({required bool enable}) async {}
  @override
  Future<bool> get enabled async => false;
}

class _FakeGps extends GeolocatorPlatform {
  bool serviceOn = true;
  LocationPermission permission = LocationPermission.whileInUse;
  final fixes = StreamController<Position>.broadcast(sync: true);

  @override
  Future<bool> isLocationServiceEnabled() async => serviceOn;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Future<LocationPermission> requestPermission() async => permission;
  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async =>
      fix(0, 0);
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      fixes.stream;
}

final _t0 = DateTime(2026, 12, 1, 8);

/// A fix [north] metres from the start, [seconds] into the trip.
Position fix(double north, int seconds, {double speed = 0, double acc = 10}) =>
    Position(
      latitude: 14.55 + north / 111195,
      longitude: 121.02,
      timestamp: _t0.add(Duration(seconds: seconds)),
      accuracy: acc,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: speed,
      speedAccuracy: 0,
    );

void main() {
  late _FakeGps gps;
  late MeterProvider meter;

  setUp(() {
    wakelockPlusPlatformInstance = _FakeWakelock();
    GeolocatorPlatform.instance = gps = _FakeGps();
    meter = MeterProvider();
  });
  tearDown(() => meter.dispose());

  Future<void> start() async {
    expect(await meter.startTrip(), isNull);
    await Future<void>.delayed(Duration.zero);
  }

  test('parked in traffic: GPS wobble adds no distance', () async {
    await start();
    for (var s = 1; s <= 120; s++) {
      gps.fixes.add(fix(s.isEven ? 6 : -4, s));
    }
    expect(meter.distanceKm, 0);
    expect(meter.currentSpeed, lessThan(5));
  });

  test('a slow crawl still counts in full', () async {
    await start();
    for (var s = 1; s <= 200; s++) {
      gps.fixes.add(fix(s * 0.8, s, speed: 0.8)); // 160 m at walking pace
    }
    expect(meter.distanceKm, closeTo(0.160, 0.011));
  });

  test('no speed from the device: worked out, not billed as waiting', () async {
    await start();
    for (var s = 1; s <= 60; s++) {
      gps.fixes.add(fix(s * 10.0, s)); // 36 km/h, speed reported as 0
    }
    expect(meter.currentSpeed, closeTo(36, 1));
    expect(meter.distanceKm, closeTo(0.6, 0.011));
  });

  test('a tunnel is kept, a GPS teleport is not', () async {
    await start();
    gps.fixes.add(fix(100, 10, speed: 10));
    gps.fixes.add(fix(1300, 100, speed: 10)); // 1.2 km in 90 s
    expect(meter.distanceKm, closeTo(1.3, 0.01));
    gps.fixes.add(fix(9000, 101, speed: 10)); // 7.7 km in 1 s
    expect(meter.distanceKm, closeTo(1.3, 0.01));
  });

  test('says why it cannot start', () async {
    gps.serviceOn = false;
    expect(await meter.startTrip(), TripBlocker.locationOff);
    gps
      ..serviceOn = true
      ..permission = LocationPermission.denied;
    expect(await meter.startTrip(), TripBlocker.permissionDenied);
    gps.permission = LocationPermission.deniedForever;
    expect(await meter.startTrip(), TripBlocker.permissionDeniedForever);
    expect(meter.isRunning, isFalse);
  });

  test('stop, resume, stop is one trip; done starts clean', () async {
    await start();
    final id = meter.tripId;
    gps.fixes.add(fix(200, 20, speed: 10));
    meter.stopTrip();
    await meter.resumeTrip();
    expect(meter.tripId, id);
    meter
      ..stopTrip()
      ..resetTrip();
    expect(meter.canResumeTrip, isFalse);
    expect(meter.totalFare, meter.baseFare);
    await start();
    expect(meter.tripId, isNot(id));
  });
}
