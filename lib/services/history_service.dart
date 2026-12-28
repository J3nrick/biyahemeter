import 'package:hive_flutter/hive_flutter.dart';
import 'package:biyahe_meter/core/models/trip_record.dart';

class HistoryService {
  static const _boxName = 'trip_history';
  Box<dynamic>? _box;
  Future<void>? _opening;

  /// Trips are plain maps, so no typed adapter is needed.
  Future<void> init() => _opening ??= _open();

  Future<void> _open() async {
    try {
      _box = await Hive.openBox(_boxName);
    } catch (_) {
      _opening = null; // let the next call try again
      rethrow;
    }
  }

  // Opens on demand: a trip can end before start-up has finished.
  Future<Box<dynamic>> _ready() async {
    await init();
    return _box!;
  }

  Future<void> saveTrip(TripRecord trip) async {
    await (await _ready()).put(trip.id, trip.toMap());
  }

  List<TripRecord> loadTrips() {
    final box = _box;
    if (box == null) return const [];
    final trips = box.values
        .whereType<Map>()
        .map((e) => TripRecord.fromMap(e))
        .toList()
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
    return trips;
  }

  Future<void> clearAll() async {
    await (await _ready()).clear();
  }

  Future<void> deleteTrip(String id) async {
    await (await _ready()).delete(id);
  }

  String exportCsv(List<TripRecord> trips) {
    final buffer = StringBuffer();
    buffer.writeln(
      'id,startedAt,endedAt,durationMin,distanceKm,waitingMin,totalFare,fuelCost,netEarnings,preset,discount',
    );
    for (final t in trips) {
      buffer.writeln(
        [
          t.id,
          t.startedAt.toIso8601String(),
          t.endedAt.toIso8601String(),
          (t.duration.inSeconds / 60).toStringAsFixed(1),
          t.distanceKm.toStringAsFixed(3),
          t.waitingMinutes.toStringAsFixed(2),
          t.totalFare.toStringAsFixed(2),
          t.fuelCost.toStringAsFixed(2),
          t.netEarnings.toStringAsFixed(2),
          '"${t.presetName}"',
          t.discountApplied ? '20%' : '0%',
        ].join(','),
      );
    }
    return buffer.toString();
  }
}
