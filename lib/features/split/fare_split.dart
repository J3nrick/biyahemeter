import 'dart:math' as math;

/// How a group divides the bill.
enum SplitMode {
  /// Everyone pays the same.
  equal,

  /// People got off at different points: each stretch of road is shared only by
  /// whoever was still in the car. Flagdown, waiting and extras stay equal.
  byDropOff,

  /// Type each amount by hand.
  custom,
}

/// One person in the group.
class Rider {
  final String name;

  /// Senior, PWD or student: 20% off this person's share of the fare only.
  final bool discounted;

  /// Where they got off, in km from the start. Null = rode to the end.
  final double? dropOffKm;

  /// Their amount in [SplitMode.custom]. Null = not typed yet.
  final double? customAmount;

  /// Already paid back the person who paid the driver.
  final bool settled;

  const Rider({
    this.name = '',
    this.discounted = false,
    this.dropOffKm,
    this.customAmount,
    this.settled = false,
  });

  Rider copyWith({
    String? name,
    bool? discounted,
    double? Function()? dropOffKm,
    double? Function()? customAmount,
    bool? settled,
  }) => Rider(
    name: name ?? this.name,
    discounted: discounted ?? this.discounted,
    dropOffKm: dropOffKm != null ? dropOffKm() : this.dropOffKm,
    customAmount: customAmount != null ? customAmount() : this.customAmount,
    settled: settled ?? this.settled,
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'discounted': discounted,
    'dropOffKm': dropOffKm,
    'customAmount': customAmount,
    'settled': settled,
  };

  factory Rider.fromMap(Map<dynamic, dynamic> m) => Rider(
    name: m['name'] as String? ?? '',
    discounted: m['discounted'] as bool? ?? false,
    dropOffKm: (m['dropOffKm'] as num?)?.toDouble(),
    customAmount: (m['customAmount'] as num?)?.toDouble(),
    settled: m['settled'] as bool? ?? false,
  );
}

/// The bill being divided, in pesos.
class SplitBill {
  /// Fare before any per-person discount.
  final double fare;

  /// The part of [fare] that grows with distance; used by [SplitMode.byDropOff].
  final double distanceFare;
  final double distanceKm;

  /// The whole fare already had the 20% taken off, so nobody gets it twice.
  final bool alreadyDiscounted;

  /// [fare] is what one head pays (jeepneys), so the bill grows with the group.
  final bool perPassenger;

  const SplitBill({
    required this.fare,
    this.distanceFare = 0,
    this.distanceKm = 0,
    this.alreadyDiscounted = false,
    this.perPassenger = false,
  });
}

/// The answer: what each rider pays.
class SplitResult {
  final List<double> shares;

  /// What the driver is owed: fare minus discounts, plus extras.
  final double toPay;

  /// Collected minus [toPay]. Positive when rounding up; in custom mode,
  /// negative means the typed amounts don't cover the bill yet.
  final double over;

  const SplitResult({
    required this.shares,
    required this.toPay,
    required this.over,
  });

  bool get balanced => over > -0.005;
}

/// Splits without ever losing a centavo: all maths is on whole centavos, and
/// what doesn't divide evenly is handed out one centavo at a time.
abstract final class SplitCalculator {
  static const discount = 0.20;

  static SplitResult split({
    required SplitBill bill,
    required List<Rider> riders,
    required SplitMode mode,
    double extras = 0,
    bool roundUp = false,
  }) {
    assert(riders.isNotEmpty);
    final n = riders.length;
    final heads = bill.perPassenger ? n : 1;
    final fareC = _c(math.max(0, bill.fare)) * heads;
    final extrasC = _c(math.max(0, extras));

    final weights = mode == SplitMode.byDropOff
        ? _dropOffWeights(bill, riders)
        : List.filled(n, 1.0);
    final fares = _allocate(fareC, weights);

    if (!bill.alreadyDiscounted) {
      for (var i = 0; i < n; i++) {
        if (riders[i].discounted) {
          fares[i] -= (fares[i] * discount).round();
        }
      }
    }
    final extraShares = _allocate(extrasC, List.filled(n, 1.0));
    final toPayC = fares.fold(0, (a, b) => a + b) + extrasC;

    var shares = [for (var i = 0; i < n; i++) fares[i] + extraShares[i]];
    if (mode == SplitMode.custom) {
      shares = [for (final r in riders) _c(math.max(0, r.customAmount ?? 0))];
    } else if (roundUp) {
      shares = [for (final s in shares) (s / 100).ceil() * 100];
    }

    final got = shares.fold(0, (a, b) => a + b);
    return SplitResult(
      shares: [for (final s in shares) s / 100],
      toPay: toPayC / 100,
      over: (got - toPayC) / 100,
    );
  }

  static int _c(double pesos) => (pesos * 100).round();

  /// Each rider's pull on the fare: an equal slice of the fixed part, plus, for
  /// every stretch between drop-offs, a slice shared by whoever was aboard.
  static List<double> _dropOffWeights(SplitBill bill, List<Rider> riders) {
    final n = riders.length;
    final km = bill.distanceKm;
    final variable = bill.distanceFare.clamp(0.0, bill.fare);
    if (km <= 0 || variable <= 0) return List.filled(n, 1.0);

    final stops = [
      for (final r in riders) (r.dropOffKm ?? km).clamp(0.0, km).toDouble(),
    ];
    // Someone has to ride to the end, or the last stretch has nobody to pay it.
    final last = stops.reduce(math.max);
    final ends = [for (final s in stops) s == last ? km : s];

    final weights = List.filled(n, (bill.fare - variable) / n);
    final cuts = {...ends}.toList()..sort();
    var from = 0.0;
    for (final cut in cuts) {
      final aboard = ends.where((e) => e >= cut).length;
      final each = variable * (cut - from) / km / aboard;
      for (var i = 0; i < n; i++) {
        if (ends[i] >= cut) weights[i] += each;
      }
      from = cut;
    }
    return weights;
  }

  /// Largest-remainder allocation; the parts always add up to [total].
  static List<int> _allocate(int total, List<double> weights) {
    final sum = weights.fold(0.0, (a, b) => a + b);
    if (sum <= 0) return _allocate(total, List.filled(weights.length, 1.0));
    final exact = [for (final w in weights) total * w / sum];
    final out = [for (final e in exact) e.floor()];
    final order = List.generate(weights.length, (i) => i)
      ..sort((a, b) {
        final d = (exact[b] - out[b]).compareTo(exact[a] - out[a]);
        return d != 0 ? d : a.compareTo(b);
      });
    var left = total - out.fold(0, (a, b) => a + b);
    for (var i = 0; left > 0; i = (i + 1) % order.length, left--) {
      out[order[i]]++;
    }
    return out;
  }
}

/// Everything a group chose for one trip; saved with it.
class FareSplit {
  final List<Rider> riders;
  final SplitMode mode;
  final double extras;
  final bool roundUp;

  /// Index of whoever paid the driver.
  final int payer;

  const FareSplit({
    required this.riders,
    this.mode = SplitMode.equal,
    this.extras = 0,
    this.roundUp = false,
    this.payer = 0,
  });

  static const minRiders = 2, maxRiders = 12;

  FareSplit copyWith({
    List<Rider>? riders,
    SplitMode? mode,
    double? extras,
    bool? roundUp,
    int? payer,
  }) => FareSplit(
    riders: riders ?? this.riders,
    mode: mode ?? this.mode,
    extras: extras ?? this.extras,
    roundUp: roundUp ?? this.roundUp,
    payer: payer ?? this.payer,
  );

  /// "Friend 2" until a name is typed; the first rider is you.
  String nameOf(int i) {
    final n = riders[i].name.trim();
    if (n.isNotEmpty) return n;
    return i == 0 ? 'Me' : 'Friend $i';
  }

  SplitResult of(SplitBill bill) => SplitCalculator.split(
    bill: bill,
    riders: riders,
    mode: mode,
    extras: extras,
    roundUp: roundUp,
  );

  Map<String, dynamic> toMap() => {
    'riders': [for (final r in riders) r.toMap()],
    'mode': mode.name,
    'extras': extras,
    'roundUp': roundUp,
    'payer': payer,
  };

  factory FareSplit.fromMap(Map<dynamic, dynamic> m) {
    final riders = [
      for (final r in (m['riders'] as List? ?? const []))
        Rider.fromMap(r as Map),
    ];
    while (riders.length < minRiders) {
      riders.add(const Rider());
    }
    return FareSplit(
      riders: riders,
      mode: SplitMode.values.asNameMap()[m['mode']] ?? SplitMode.equal,
      extras: (m['extras'] as num?)?.toDouble() ?? 0,
      roundUp: m['roundUp'] as bool? ?? false,
      payer: ((m['payer'] as num?)?.toInt() ?? 0).clamp(0, riders.length - 1),
    );
  }
}
