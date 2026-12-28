import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

class ThemeProvider extends ChangeNotifier {
  static const _key = 'dark_mode';
  final Box<dynamic>? _store;
  bool _isDarkMode;

  /// Remembers the last choice; the first launch follows the phone.
  ThemeProvider([this._store])
    : _isDarkMode =
          _store?.get(_key) as bool? ??
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
              Brightness.dark;

  bool get isDarkMode => _isDarkMode;

  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    _store?.put(_key, _isDarkMode);
    notifyListeners();
  }
}
