import 'package:flutter/material.dart';

/// Ticket paper. Conductors' tickets come in different colours so a glance
/// tells you which fare it is; here each kind of ride gets its own stock.
enum Stock {
  yellow(Color(0xFFF6D860)),
  pink(Color(0xFFF4B3BE)),
  orange(Color(0xFFF8BC94)),
  mint(Color(0xFFAFDDB5)),
  blue(Color(0xFFA9D5EE)),
  white(Color(0xFFE6EBE0));

  const Stock(this.color);
  final Color color;
}

/// The two colours a ticket is printed in. By day: ink on coloured paper. At
/// night the same two swap, so the screen stays dark in the car.
class Print {
  const Print(this.paper, this.ink);

  factory Print.of(BuildContext context, Stock stock) =>
      Theme.of(context).brightness == Brightness.dark
      ? Print(bottleLit, stock.color)
      : Print(stock.color, bottle);

  /// Bottle green: the one ink everything is printed with.
  static const bottle = Color(0xFF0F3D34);

  /// The same green, lifted so a ticket stands out from the night map.
  static const bottleLit = Color(0xFF14473C);

  final Color paper;
  final Color ink;

  Color get rule => ink.withValues(alpha: 0.28);
}
