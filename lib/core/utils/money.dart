import 'package:intl/intl.dart';

final _exact = NumberFormat.currency(locale: 'en_PH', symbol: '₱');
final _whole = NumberFormat.currency(
  locale: 'en_PH',
  symbol: '₱',
  decimalDigits: 0,
);

/// An amount: ₱1,204.50. Always with centavos, so columns line up.
String money(double v) => _exact.format(v);

/// A rate inside a sentence: ₱65, ₱13.50.
String rate(double v) =>
    v == v.roundToDouble() ? _whole.format(v) : _exact.format(v);

/// 14, 14.5
String plain(double v) => v == v.roundToDouble()
    ? v.toStringAsFixed(0)
    : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
