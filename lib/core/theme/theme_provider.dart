import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

/// Day, night, or whatever the phone is set to (the default).
class ThemeProvider extends ChangeNotifier {
  static const _key = 'theme_mode';

  /// Older versions only stored on/off.
  static const _oldKey = 'dark_mode';

  ThemeProvider([this._store]) {
    final saved = ThemeMode.values.asNameMap()[_store?.get(_key)];
    final old = _store?.get(_oldKey);
    _mode =
        saved ??
        (old is bool
            ? (old ? ThemeMode.dark : ThemeMode.light)
            : ThemeMode.system);
  }

  final Box<dynamic>? _store;
  late ThemeMode _mode;

  ThemeMode get mode => _mode;

  void setMode(ThemeMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    _store?.put(_key, mode.name);
    notifyListeners();
  }
}
