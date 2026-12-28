import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:biyahe_meter/core/app_info.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/theme/theme_provider.dart';
import 'package:biyahe_meter/core/utils/reduced_motion.dart';
import 'package:biyahe_meter/features/fare/fare_matrix_provider.dart';
import 'package:biyahe_meter/features/history/history_provider.dart';
import 'package:biyahe_meter/features/meter/home_screen.dart';
import 'package:biyahe_meter/features/meter/meter_provider.dart';
import 'package:biyahe_meter/features/onboarding/agreements_provider.dart';
import 'package:biyahe_meter/features/onboarding/agreements_screen.dart';
import 'package:biyahe_meter/features/onboarding/premium_splash_view.dart';
import 'package:biyahe_meter/features/split/barkada_provider.dart';
import 'package:biyahe_meter/services/analytics_service.dart';
import 'package:biyahe_meter/services/history_service.dart';
import 'package:biyahe_meter/services/map_cache_service.dart';
import 'package:biyahe_meter/services/receipt_service.dart';
import 'package:biyahe_meter/services/sos_service.dart';
import 'package:biyahe_meter/services/trip_live_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    FlutterNativeSplash.remove();
  } catch (_) {}

  await Hive.initFlutter();

  final historyService = HistoryService();
  final mapCache = MapCacheService();
  final fareMatrix = FareMatrixProvider();
  final meter = MeterProvider();
  Box<dynamic>? appState;
  try {
    appState = await Hive.openBox('app_state');
    meter.restoreFrom(appState);
    fareMatrix
      ..selectPreset(meter.activePreset.id)
      ..setDiscountEnabled(meter.discountEnabled);
  } catch (_) {}
  meter.applyFareMatrix(fareMatrix);
  final agreements = AgreementsProvider(appState);
  final barkada = BarkadaProvider(appState);
  final theme = ThemeProvider(appState);
  final historyProvider = HistoryProvider(historyService, AnalyticsService());

  // Kick off non-blocking init in background
  Future<void> warmUp() async {
    try {
      await historyService.init();
      await historyProvider.load();
    } catch (_) {}
    try {
      await mapCache.init();
    } catch (_) {}
  }

  warmUp();
  TripLiveService().init(meter);

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  LicenseRegistry.addLicense(() async* {
    for (final (font, file) in const [
      ('Saira', 'OFL-Saira'),
      ('Saira Stencil One', 'OFL-SairaStencilOne'),
    ]) {
      yield LicenseEntryWithLineBreaks(
        [font],
        await rootBundle.loadString('assets/fonts/$file.txt'),
      );
    }
  });

  runApp(
    BiyaheMeterApp(
      agreements: agreements,
      barkada: barkada,
      theme: theme,
      fareMatrix: fareMatrix,
      meter: meter,
      history: historyProvider,
      mapCache: mapCache,
    ),
  );
}

class BiyaheMeterApp extends StatelessWidget {
  final AgreementsProvider agreements;
  final BarkadaProvider barkada;
  final ThemeProvider theme;
  final FareMatrixProvider fareMatrix;
  final MeterProvider meter;
  final HistoryProvider history;
  final MapCacheService mapCache;

  const BiyaheMeterApp({
    super.key,
    required this.agreements,
    required this.barkada,
    required this.theme,
    required this.fareMatrix,
    required this.meter,
    required this.history,
    required this.mapCache,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: barkada),
        ChangeNotifierProvider.value(value: agreements),
        ChangeNotifierProvider.value(value: fareMatrix),
        ChangeNotifierProvider.value(value: meter),
        ChangeNotifierProvider.value(value: history),
        ChangeNotifierProvider.value(value: mapCache),
        Provider(create: (_) => ReceiptService()),
        Provider(create: (_) => SosService()),
        Provider(create: (_) => AnalyticsService()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) => MaterialApp(
          title: AppInfo.name,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeProvider.mode,
          scrollBehavior: const MaterialScrollBehavior().copyWith(
            scrollbars: false,
          ),
          builder: (context, child) {
            final dark = Theme.of(context).brightness == Brightness.dark;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
                statusBarBrightness: dark ? Brightness.dark : Brightness.light,
                systemNavigationBarColor: Theme.of(
                  context,
                ).scaffoldBackgroundColor,
                systemNavigationBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
              ),
              child: applyReducedMotion(context, child),
            );
          },
          home: const _SplashGate(),
        ),
      ),
    );
  }
}

/// Splash -> agreements (or straight to home once accepted). The next screen is
/// built behind the finished logo, then opened with a GPS-ping iris.
class _SplashGate extends StatefulWidget {
  const _SplashGate();

  @override
  State<_SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<_SplashGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _iris = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  bool _appMounted = false;
  bool _splashGone = false;
  // Read once: accepting later must not swap the agreements screen for home.
  late final bool _accepted;

  @override
  void initState() {
    super.initState();
    _accepted = context.read<AgreementsProvider>().allAccepted;
  }

  @override
  void dispose() {
    _iris.dispose();
    super.dispose();
  }

  void _mountApp() {
    if (mounted && !_appMounted) setState(() => _appMounted = true);
  }

  Future<void> _openApp() async {
    _mountApp();
    // Skipped early: let the new screen lay out once before it's revealed.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _iris.value = 1;
    } else {
      await _iris.forward();
    }
    if (mounted) setState(() => _splashGone = true);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!_splashGone)
          SplashScreen(
            key: const ValueKey('splash'),
            quick: _accepted,
            onReady: _mountApp,
            onFinish: _openApp,
          ),
        if (_appMounted)
          IgnorePointer(
            key: const ValueKey('app'),
            ignoring: !_splashGone,
            child: SplashIris(
              animation: _iris,
              child: _accepted ? const HomeScreen() : const AgreementsScreen(),
            ),
          ),
      ],
    );
  }
}
