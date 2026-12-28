import 'package:flutter_test/flutter_test.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';

void main() {
  test('every ride explains its price, and old trips keep their name', () {
    for (final p in FarePreset.presets) {
      final line = p.rateLine(base: p.flagdown, gasPrice: 62.5, kmPerLiter: 12);
      expect(line, contains('₱'));
      expect(line, endsWith('.'));
      expect(FarePreset.named(p.name), same(p));
      expect(FarePreset.signOf(p.name), p.sign);
      final cells = p.rates(
        base: p.flagdown,
        gasPrice: 62.5,
        kmPerLiter: 12,
      );
      expect(cells.length, inInclusiveRange(2, 3), reason: p.name);
    }
    expect(FarePreset.named('Something older'), isNull);
    expect(FarePreset.signOf('Something older'), 'Something older');
    final jeep = FarePreset.byId(FarePresetId.jeepney);
    expect(
      jeep.rateLine(base: 14, gasPrice: 62.5, kmPerLiter: 12),
      '₱14 for the first 4 km, then ₱2 per km, each passenger.',
    );
    expect(jeep.rates(base: 14, gasPrice: 62.5, kmPerLiter: 12), [
      ('₱14', 'first 4 km'),
      ('₱2', 'each km after'),
    ]);
  });
}
