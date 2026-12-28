import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:biyahe_meter/features/split/fare_split.dart';

/// Whether you're riding solo or with a group, and who's in it. Remembered
/// across trips, so the usual barkada doesn't have to be typed again.
class BarkadaProvider extends ChangeNotifier {
  BarkadaProvider([this._store]) {
    final saved = _store?.get(_key);
    if (saved is! Map) return;
    _riding = saved['riding'] as bool? ?? false;
    _count = ((saved['count'] as num?)?.toInt() ?? _count).clamp(
      FareSplit.minRiders,
      FareSplit.maxRiders,
    );
    _names = [...?(saved['names'] as List?)?.whereType<String>()];
    _payTo = saved['payTo'] as String? ?? '';
  }

  static const _key = 'barkada';
  final Box<dynamic>? _store;

  bool _riding = false;
  int _count = 4;
  List<String> _names = [];
  String _payTo = '';

  /// True when the next fare will be shared.
  bool get riding => _riding;
  int get count => _count;

  /// Where friends send their share, e.g. a GCash number. Stays on this device
  /// and only goes into messages the user shares.
  String get payTo => _payTo;

  void setRiding(bool value) {
    if (_riding == value) return;
    _riding = value;
    _save();
  }

  void setCount(int value) {
    final v = value.clamp(FareSplit.minRiders, FareSplit.maxRiders);
    if (_count == v) return;
    _count = v;
    _save();
  }

  void setPayTo(String value) {
    _payTo = value.trim();
    _save();
  }

  /// A fresh split for a new trip, with last time's names filled in.
  FareSplit newSplit() => FareSplit(
    riders: [
      for (var i = 0; i < _count; i++)
        Rider(name: i < _names.length ? _names[i] : ''),
    ],
  );

  /// Keeps this group for next time.
  void remember(FareSplit split) {
    _count = split.riders.length;
    _names = [for (final r in split.riders) r.name.trim()];
    _save();
  }

  void _save() {
    _store?.put(_key, {
      'riding': _riding,
      'count': _count,
      'names': _names,
      'payTo': _payTo,
    });
    notifyListeners();
  }
}
