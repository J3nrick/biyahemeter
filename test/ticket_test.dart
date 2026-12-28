import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/theme/stock.dart';
import 'package:biyahe_meter/core/widgets/punched_ticket.dart';

void main() {
  const print = Print(Color(0xFFF6D860), Print.bottle);

  test('ten marks at a time; the tenth stays until the eleventh km', () {
    expect(PunchLayout.pageOf(0), 0);
    expect(PunchLayout.pageOf(9.99), 0);
    expect(PunchLayout.pageOf(10.4), 0);
    expect(PunchLayout.pageOf(11), 1);
    expect(PunchLayout.pageOf(20.9), 1);
    expect(PunchLayout.pageOf(21), 2);
  });

  test('marks stay inside the ticket on narrow and wide screens', () {
    for (final w in [280.0, 320.0, 390.0, 600.0]) {
      final l = PunchLayout(w);
      expect(l.centre(0).dx - l.radius, greaterThanOrEqualTo(0));
      expect(l.centre(9).dx + l.radius, lessThanOrEqualTo(w));
      expect(
        l.centre(1).dx - l.centre(0).dx,
        greaterThan(l.radius * 2),
        reason: 'marks overlap at $w',
      );
    }
  });

  testWidgets('a finished kilometre is a real hole: what’s behind it shows', (
    tester,
  ) async {
    var behind = 0;
    Widget app(double km) => MaterialApp(
      home: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => behind++,
            ),
          ),
          PunchedTicket(
            km: km,
            colors: print,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
    final mark = PunchLayout(800).centre(0);

    await tester.pumpWidget(app(0.4));
    await tester.tapAt(mark);
    expect(behind, 0);

    await tester.pumpWidget(app(1.1));
    await tester.pumpAndSettle();
    await tester.tapAt(mark);
    expect(behind, 1);
  });

  test('every ride explains its price, and old trips keep their paper', () {
    for (final p in FarePreset.presets) {
      final line = p.rateLine(base: p.flagdown, gasPrice: 62.5, kmPerLiter: 12);
      expect(line, contains('₱'));
      expect(line, endsWith('.'));
      expect(FarePreset.stockOf(p.name), p.stock);
      expect(FarePreset.signOf(p.name), p.sign);
    }
    expect(FarePreset.signOf('Something older'), 'Something older');
    final jeep = FarePreset.byId(FarePresetId.jeepney);
    expect(
      jeep.rateLine(base: 14, gasPrice: 62.5, kmPerLiter: 12),
      '₱14 for the first 4 km, then ₱2 per km, each passenger.',
    );
  });
}
