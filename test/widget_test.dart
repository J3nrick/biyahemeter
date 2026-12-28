import 'package:flutter_test/flutter_test.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/utils/trip_calculator.dart';

void main() {
  group('TripCalculator', () {
    test('base fare is 45.0', () {
      expect(TripCalculator.baseFare, 45.0);
    });

    test('calculates fuel-based fare correctly', () {
      // 10 km, 10 km/L, ₱65/L → fuel cost = 1L * 65 = 65
      final fare = TripCalculator.calculateFare(
        distanceKm: 10,
        kmPerLiter: 10,
        gasPricePerLiter: 65,
      );
      expect(fare, 45.0 + 65.0);
    });

    test('calculates waiting surcharge', () {
      expect(TripCalculator.calculateWaitingSurcharge(5), 10.0);
    });

    test('total fare includes fuel + waiting', () {
      final total = TripCalculator.calculateTotalFare(
        distanceKm: 10,
        kmPerLiter: 10,
        gasPricePerLiter: 65,
        waitingMinutes: 5,
      );
      expect(total, 45.0 + 65.0 + 10.0);
    });

    test('LTFRB regular taxi matrix with 20% discount', () {
      final breakdown = TripCalculator.calculateBreakdown(
        preset: FarePreset.byId(FarePresetId.regularTaxi),
        distanceKm: 10,
        waitingMinutes: 5,
        kmPerLiter: 12,
        gasPricePerLiter: 62.5,
        applyDiscount: true,
        discountPercent: 20,
      );
      // 65 + (10*13.50) + (5*2) = 65 + 135 + 10 = 210; 20% off => 168
      expect(breakdown.subtotal, 210.0);
      expect(breakdown.discountAmount, 42.0);
      expect(breakdown.total, 168.0);
    });

    test('jeepney minimum fare covers the first 4 km', () {
      double fare(double km) => TripCalculator.calculateBreakdown(
        preset: FarePreset.byId(FarePresetId.jeepney),
        distanceKm: km,
        waitingMinutes: 12,
        kmPerLiter: 12,
        gasPricePerLiter: 62.5,
      ).total;
      expect(fare(2.5), 14);
      expect(fare(4), 14);
      expect(fare(7), 20); // 14 + 3 km × ₱2; jeepneys don't charge waiting
    });
  });
}
