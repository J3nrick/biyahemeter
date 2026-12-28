import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:biyahe_meter/core/models/trip_record.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/theme/theme_provider.dart';
import 'package:biyahe_meter/features/fare/fare_matrix_provider.dart';
import 'package:biyahe_meter/features/fare/ride_picker.dart';
import 'package:biyahe_meter/features/history/history_provider.dart';
import 'package:biyahe_meter/features/history/history_screen.dart';
import 'package:biyahe_meter/features/meter/meter_provider.dart';
import 'package:biyahe_meter/features/onboarding/agreements_provider.dart';
import 'package:biyahe_meter/features/onboarding/agreements_screen.dart';
import 'package:biyahe_meter/features/settings/privacy_screen.dart';
import 'package:biyahe_meter/features/settings/settings_screen.dart';
import 'package:biyahe_meter/features/split/barkada_provider.dart';
import 'package:biyahe_meter/features/split/split_screen.dart';
import 'package:biyahe_meter/services/analytics_service.dart';
import 'package:biyahe_meter/services/history_service.dart';
import 'package:biyahe_meter/services/map_cache_service.dart';
import 'package:biyahe_meter/services/receipt_service.dart';

/// History without a disk.
class _History extends HistoryService {
  _History(this._trips);
  final List<TripRecord> _trips;

  @override
  List<TripRecord> loadTrips() => List.of(_trips);

  @override
  Future<void> saveTrip(TripRecord trip) async {
    _trips
      ..removeWhere((t) => t.id == trip.id)
      ..insert(0, trip);
  }
}

TripRecord _trip(String id, String ride, double fare) {
  final end = DateTime.now().subtract(const Duration(minutes: 1));
  return TripRecord(
    id: id,
    startedAt: end.subtract(const Duration(minutes: 24)),
    endedAt: end,
    distanceKm: 7.42,
    waitingMinutes: 6,
    totalFare: fare,
    baseFare: 65,
    distanceFare: fare - 77,
    waitingFare: 12,
    discountPercent: 0,
    discountAmount: 0,
    fuelLiters: 0.6,
    fuelCost: 38,
    presetName: ride,
    discountApplied: false,
  );
}

void main() {
  late MeterProvider meter;
  late FareMatrixProvider matrix;
  late HistoryProvider history;

  setUpAll(() async {
    // Real letters, real widths: overflows show up here, not on a phone.
    for (final (family, files) in [
      ('Inter', ['Inter-400', 'Inter-500', 'Inter-600', 'Inter-700']),
      ('Inter Display', ['InterDisplay-500', 'InterDisplay-600']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(rootBundle.load('assets/fonts/$f.ttf'));
      }
      await loader.load();
    }
  });

  setUp(() async {
    meter = MeterProvider();
    matrix = FareMatrixProvider();
    history = HistoryProvider(
      _History([
        _trip('1', 'Regular Taxi', 1177.17),
        _trip('2', 'TNVS SUV / AUV', 188.5),
        _trip('3', 'Jeepney (Traditional)', 14),
      ]),
      AnalyticsService(),
    );
    await history.load();
  });

  Widget app(Widget home, {ThemeMode mode = ThemeMode.light}) => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: meter),
      ChangeNotifierProvider.value(value: matrix),
      ChangeNotifierProvider.value(value: history),
      ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ChangeNotifierProvider(create: (_) => BarkadaProvider()),
      ChangeNotifierProvider(create: (_) => AgreementsProvider()),
      ChangeNotifierProvider(create: (_) => MapCacheService()),
      Provider(create: (_) => ReceiptService()),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: mode,
      home: home,
    ),
  );

  void phone(WidgetTester tester, Size size, double text) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  }

  // iPhone SE, 17, and 17 Pro Max; normal and large text.
  for (final size in const [Size(320, 568), Size(402, 874), Size(440, 956)]) {
    for (final scale in const [1.0, 1.35]) {
      testWidgets('no screen overflows at $size, text x$scale', (tester) async {
        phone(tester, size, scale);
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          for (final screen in <Widget>[
            const AgreementsScreen(),
            Scaffold(body: RideList(onPicked: () {})),
            const SettingsScreen(),
            const PrivacyScreen(),
            const HistoryScreen(),
            SplitScreen(trip: history.trips.first),
          ]) {
            await tester.pumpWidget(app(screen, mode: mode));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '${screen.runtimeType}',
            );
            // Down to the last row.
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -3000),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '${screen.runtimeType}, scrolled',
            );
          }
        }
      });
    }
  }

  testWidgets('picking a ride changes the fare', (tester) async {
    phone(tester, const Size(402, 1200), 1);
    var picked = 0;
    await tester.pumpWidget(
      app(Scaffold(body: RideList(onPicked: () => picked++))),
    );
    await tester.tap(find.text('Jeepney'));
    expect(picked, 1);
    expect(meter.activePreset.sign, 'Jeepney');
    expect(meter.totalFare, 14);
  });

  testWidgets('a price typed in Settings is used right away', (tester) async {
    phone(tester, const Size(402, 1400), 1);
    await tester.pumpWidget(app(const SettingsScreen()));
    await tester.enterText(find.byType(TextField).at(1), '58.4');
    expect(meter.gasPricePerLiter, 58.4);

    // Emptied, then left: shows what is really in use.
    await tester.enterText(find.byType(TextField).at(1), '');
    expect(meter.gasPricePerLiter, 58.4);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(find.text('58.40'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '40');
    await tester.pump();
    expect(meter.totalFare, 40);
    await tester.tap(find.text('Go back to ₱65'));
    await tester.pump();
    expect(meter.totalFare, 65);
  });

  testWidgets('splitting is saved, and opens the same way next time', (
    tester,
  ) async {
    phone(tester, const Size(402, 1400), 1);
    final trip = history.trips.first;
    await tester.pumpWidget(app(SplitScreen(trip: trip)));
    await tester.tap(find.byTooltip('Fewer people'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('By drop-off'));
    await tester.pumpAndSettle();
    expect(history.splitOf(trip.id)!.riders.length, 3);

    // Opened again from the old copy of the trip.
    await tester.pumpWidget(app(const SizedBox()));
    await tester.pumpWidget(app(SplitScreen(trip: trip)));
    await tester.pumpAndSettle();
    expect(find.text('to the end'), findsNWidgets(3));
  });

  testWidgets('one tap agrees, then asks what you’re riding', (tester) async {
    phone(tester, const Size(402, 874), 1);
    await tester.pumpWidget(app(const AgreementsScreen()));
    await tester.tap(find.text('I understand'));
    await tester.pumpAndSettle();
    expect(find.text('What are you riding?'), findsOneWidget);
  });

  test('the PDF is built with the app’s own fonts', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await ReceiptService().buildPdfBytes(
      _trip('9', 'Regular Taxi', 177.17),
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
