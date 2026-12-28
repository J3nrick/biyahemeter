import 'package:biyahe_meter/core/utils/money.dart';

enum FarePresetId {
  regularTaxi,
  tnvs, // sedan; name kept so saved settings still match
  tnvsHatchback,
  tnvsSuv,
  jeepney, // traditional
  modernJeepney,
  tricycle,
  fuelBased,
}

/// Immutable LTFRB / custom fare matrix preset.
class FarePreset {
  final FarePresetId id;

  /// Full name; saved with each trip, so don't reword it.
  final String name;

  /// Short name, as people say it.
  final String sign;

  final String description;
  final double flagdown;

  /// Distance already covered by [flagdown] (a jeepney's first 4 km).
  final double includedKm;
  final double ratePerKm;
  final double waitingPerMinute;
  final bool isFuelBased;

  /// The fare is per head (jeepney), not per vehicle: a group pays it each.
  final bool perPassenger;

  const FarePreset({
    required this.id,
    required this.name,
    required this.sign,
    required this.description,
    required this.flagdown,
    this.includedKm = 0,
    required this.ratePerKm,
    required this.waitingPerMinute,
    this.isFuelBased = false,
    this.perPassenger = false,
  });

  /// Bump whenever a flagdown below changes. Saved base fares from an older
  /// version are dropped, so nobody keeps metering on last year's rate.
  static const ratesVersion = 2;
  static const ratesAsOf = 'Sept 28, 2026';

  /// LTFRB fares in effect from 28 September 2026. TNVS surge is not modelled.
  static const List<FarePreset> presets = [
    FarePreset(
      id: FarePresetId.regularTaxi,
      name: 'Regular Taxi',
      sign: 'Taxi',
      description: 'Any metered city taxi',
      flagdown: 65.0,
      ratePerKm: 13.50,
      waitingPerMinute: 2.0,
    ),
    FarePreset(
      id: FarePresetId.tnvs,
      name: 'TNVS Sedan',
      sign: 'TNVS sedan',
      description: 'Ride-hailing, before surge and pick-up fees',
      flagdown: 65.0,
      ratePerKm: 15.0,
      waitingPerMinute: 2.0,
    ),
    FarePreset(
      id: FarePresetId.tnvsHatchback,
      name: 'TNVS Hatchback',
      sign: 'TNVS hatchback',
      description: 'Ride-hailing, before surge and pick-up fees',
      flagdown: 55.0,
      ratePerKm: 13.0,
      waitingPerMinute: 2.0,
    ),
    FarePreset(
      id: FarePresetId.tnvsSuv,
      name: 'TNVS SUV / AUV',
      sign: 'TNVS SUV',
      description: 'Ride-hailing 6-seater, before surge and pick-up fees',
      flagdown: 75.0,
      ratePerKm: 18.0,
      waitingPerMinute: 2.0,
    ),
    FarePreset(
      id: FarePresetId.jeepney,
      name: 'Jeepney (Traditional)',
      sign: 'Jeepney',
      description: 'Per passenger',
      flagdown: 14.0,
      includedKm: 4,
      perPassenger: true,
      ratePerKm: 2.0,
      waitingPerMinute: 0.0,
    ),
    FarePreset(
      id: FarePresetId.modernJeepney,
      name: 'Jeepney (Modern)',
      sign: 'Modern jeepney',
      description: 'Per passenger',
      flagdown: 17.0,
      includedKm: 4,
      perPassenger: true,
      ratePerKm: 2.40,
      waitingPerMinute: 0.0,
    ),
    FarePreset(
      id: FarePresetId.tricycle,
      name: 'Tricycle',
      sign: 'Tricycle',
      description: 'Set by your LGU or TODA. Change it to match yours',
      flagdown: 20.0,
      ratePerKm: 10.0,
      waitingPerMinute: 1.0,
    ),
    FarePreset(
      id: FarePresetId.fuelBased,
      name: 'Own Car (Fuel Cost)',
      sign: 'Own car',
      description: 'What the trip costs you in gas',
      flagdown: 45.0,
      ratePerKm: 0.0,
      waitingPerMinute: 2.0,
      isFuelBased: true,
    ),
  ];

  /// "₱65 to start, then ₱13.50 per km and ₱2 per minute waiting."
  String rateLine({
    required double base,
    required double gasPrice,
    required double kmPerLiter,
  }) {
    if (isFuelBased) {
      return '${rate(base)} to start, plus gas at ${rate(gasPrice)} per liter, '
          '${plain(kmPerLiter)} km per liter.';
    }
    final start = includedKm > 0
        ? '${rate(base)} for the first ${plain(includedKm)} km'
        : '${rate(base)} to start';
    final wait = waitingPerMinute > 0
        ? ' and ${rate(waitingPerMinute)} per minute waiting'
        : '';
    return '$start, then ${rate(ratePerKm)} per km$wait'
        '${perPassenger ? ', each passenger' : ''}.';
  }

  /// The rates at a glance: amount, then what it's for.
  List<(String, String)> rates({
    required double base,
    required double gasPrice,
    required double kmPerLiter,
  }) => [
    if (isFuelBased) ...[
      (rate(gasPrice), 'per liter'),
      (plain(kmPerLiter), 'km per liter'),
    ] else if (includedKm > 0) ...[
      (rate(base), 'first ${plain(includedKm)} km'),
      (rate(ratePerKm), 'each km after'),
    ] else ...[
      (rate(base), 'to start'),
      (rate(ratePerKm), 'per km'),
    ],
    if (waitingPerMinute > 0) (rate(waitingPerMinute), 'per min waiting'),
  ];

  /// The preset a saved trip was made with; trips only remember its [name].
  static FarePreset? named(String name) {
    for (final p in presets) {
      if (p.name == name) return p;
    }
    return null;
  }

  /// Short name for a saved trip.
  static String signOf(String name) => named(name)?.sign ?? name;

  static FarePreset byId(FarePresetId id) =>
      presets.firstWhere((p) => p.id == id, orElse: () => presets.first);
}
