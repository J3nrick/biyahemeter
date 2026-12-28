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
  final String name;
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
      description: 'Flagdown + per km + per minute of waiting',
      flagdown: 65.0,
      ratePerKm: 13.50,
      waitingPerMinute: 2.0,
    ),
    FarePreset(
      id: FarePresetId.tnvs,
      name: 'TNVS Sedan',
      description: 'Ride-hailing sedan, before surge and pick-up fees',
      flagdown: 65.0,
      ratePerKm: 15.0,
      waitingPerMinute: 2.0,
    ),
    FarePreset(
      id: FarePresetId.tnvsHatchback,
      name: 'TNVS Hatchback',
      description: 'Ride-hailing hatchback, before surge and pick-up fees',
      flagdown: 55.0,
      ratePerKm: 13.0,
      waitingPerMinute: 2.0,
    ),
    FarePreset(
      id: FarePresetId.tnvsSuv,
      name: 'TNVS SUV / AUV',
      description: 'Ride-hailing 6-seater, before surge and pick-up fees',
      flagdown: 75.0,
      ratePerKm: 18.0,
      waitingPerMinute: 2.0,
    ),
    FarePreset(
      id: FarePresetId.jeepney,
      name: 'Jeepney (Traditional)',
      description: 'Per passenger. Minimum fare covers the first 4 km',
      flagdown: 14.0,
      includedKm: 4,
      perPassenger: true,
      ratePerKm: 2.0,
      waitingPerMinute: 0.0,
    ),
    FarePreset(
      id: FarePresetId.modernJeepney,
      name: 'Jeepney (Modern)',
      description: 'Per passenger. Minimum fare covers the first 4 km',
      flagdown: 17.0,
      includedKm: 4,
      perPassenger: true,
      ratePerKm: 2.40,
      waitingPerMinute: 0.0,
    ),
    FarePreset(
      id: FarePresetId.tricycle,
      name: 'Tricycle',
      description: 'Set by your LGU or TODA. Adjust the base fare to match',
      flagdown: 20.0,
      ratePerKm: 10.0,
      waitingPerMinute: 1.0,
    ),
    FarePreset(
      id: FarePresetId.fuelBased,
      name: 'Own Car (Fuel Cost)',
      description: 'Base amount + the gas the trip used',
      flagdown: 45.0,
      ratePerKm: 0.0,
      waitingPerMinute: 2.0,
      isFuelBased: true,
    ),
  ];

  static FarePreset byId(FarePresetId id) =>
      presets.firstWhere((p) => p.id == id, orElse: () => presets.first);
}
