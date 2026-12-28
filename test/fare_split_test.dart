import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:biyahe_meter/features/split/barkada_provider.dart';
import 'package:biyahe_meter/features/split/fare_split.dart';

void main() {
  SplitResult run(
    double fare,
    List<Rider> riders, {
    SplitMode mode = SplitMode.equal,
    double distanceFare = 0,
    double km = 0,
    double extras = 0,
    bool roundUp = false,
    bool alreadyDiscounted = false,
  }) => SplitCalculator.split(
    bill: SplitBill(
      fare: fare,
      distanceFare: distanceFare,
      distanceKm: km,
      alreadyDiscounted: alreadyDiscounted,
    ),
    riders: riders,
    mode: mode,
    extras: extras,
    roundUp: roundUp,
  );

  double sum(SplitResult r) =>
      (r.shares.fold(0.0, (a, b) => a + b) * 100).round() / 100;

  const r = Rider();

  test('equal: the odd centavo goes to someone, never missing', () {
    final s = run(100, [r, r, r]);
    expect(s.shares, [33.34, 33.33, 33.33]);
    expect(sum(s), 100);
    expect(s.over, 0);
  });

  test('toll and tip are shared too', () {
    final s = run(200, [r, r, r, r], extras: 60);
    expect(s.shares, everyElement(65));
    expect(s.toPay, 260);
  });

  test('20% comes off that person’s fare only, not the toll', () {
    final s = run(200, [r, const Rider(discounted: true)], extras: 40);
    expect(s.shares, [120, 100]); // 100+20 and 80+20
    expect(s.toPay, 220);
  });

  test('no second discount when the whole fare already had it', () {
    final s = run(
      160,
      [r, const Rider(discounted: true)],
      alreadyDiscounted: true,
    );
    expect(s.shares, [80, 80]);
  });

  test('round up: whole pesos, with the extra reported', () {
    final s = run(100, [r, r, r], roundUp: true);
    expect(s.shares, everyElement(34));
    expect(s.toPay, 100);
    expect(s.over, 2);
  });

  test('by drop-off: you only pay for the road you rode', () {
    // ₱200 = ₱80 fixed + ₱120 for 10 km. A leaves at 5 km.
    final s = run(
      200,
      [const Rider(dropOffKm: 5), r],
      mode: SplitMode.byDropOff,
      distanceFare: 120,
      km: 10,
    );
    // A: 40 + half of the first 5 km (30). B: 40 + 30 + all of the last 5 (60).
    expect(s.shares, [70, 130]);
  });

  test('by drop-off: the last ones out cover the end of the trip', () {
    final s = run(
      200,
      [const Rider(dropOffKm: 4), const Rider(dropOffKm: 4)],
      mode: SplitMode.byDropOff,
      distanceFare: 120,
      km: 10,
    );
    expect(s.shares, [100, 100]);
  });

  test('by drop-off: falls back to equal with no distance', () {
    expect(run(65, [r, r], mode: SplitMode.byDropOff).shares, [32.5, 32.5]);
  });

  test('custom: says how much is still missing', () {
    final s = run(300, [
      const Rider(customAmount: 100),
      const Rider(customAmount: 150),
      r,
    ], mode: SplitMode.custom);
    expect(s.shares, [100, 150, 0]);
    expect(s.over, -50);
    expect(s.balanced, isFalse);
  });

  test('jeepney fares are per head, so the bill grows with the group', () {
    final s = SplitCalculator.split(
      bill: const SplitBill(fare: 14, perPassenger: true),
      riders: [r, r, const Rider(discounted: true)],
      mode: SplitMode.equal,
    );
    expect(s.shares, [14, 14, 11.2]);
    expect(s.toPay, 39.2);
  });

  test('any fare, group and mix adds up to the centavo', () {
    final rng = Random(7);
    for (var i = 0; i < 3000; i++) {
      final km = rng.nextDouble() * 40;
      final distanceFare = km * 13.5;
      final fare = 65 + distanceFare + rng.nextDouble() * 60;
      final riders = [
        for (var j = 0; j < 2 + rng.nextInt(11); j++)
          Rider(
            discounted: rng.nextInt(4) == 0,
            dropOffKm: rng.nextBool() ? rng.nextDouble() * km : null,
          ),
      ];
      final s = run(
        fare,
        riders,
        mode: rng.nextBool() ? SplitMode.equal : SplitMode.byDropOff,
        distanceFare: distanceFare,
        km: km,
        extras: rng.nextInt(200).toDouble(),
      );
      expect(sum(s), closeTo(s.toPay, 0.001));
      expect(s.over, 0);
      expect(s.shares.every((x) => x >= 0), isTrue);
    }
  });

  test('the barkada and a saved split survive a restart', () async {
    Hive.init(Directory.systemTemp.createTempSync('split').path);
    var box = await Hive.openBox<dynamic>('split_test');
    const split = FareSplit(
      riders: [
        Rider(name: 'Jen'),
        Rider(name: 'Marco', discounted: true, dropOffKm: 3.5),
        Rider(name: 'Bea', settled: true),
      ],
      mode: SplitMode.byDropOff,
      extras: 45,
      payer: 1,
    );
    BarkadaProvider(box)
      ..setRiding(true)
      ..setPayTo('0917 000 0000')
      ..remember(split);
    await box.put('s', split.toMap());
    await box.close();
    box = await Hive.openBox<dynamic>('split_test');

    final back = BarkadaProvider(box);
    expect(back.riding, isTrue);
    expect(back.payTo, '0917 000 0000');
    expect(back.newSplit().riders.map((e) => e.name), ['Jen', 'Marco', 'Bea']);
    // Names carry over; one trip's discounts and drop-offs don't.
    expect(back.newSplit().riders[1].discounted, isFalse);

    final saved = FareSplit.fromMap(box.get('s') as Map);
    expect(saved.mode, SplitMode.byDropOff);
    expect(saved.payer, 1);
    expect(saved.riders[1].dropOffKm, 3.5);
    expect(saved.riders[2].settled, isTrue);
    await box.deleteFromDisk();
  });
}
