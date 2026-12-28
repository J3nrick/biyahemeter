import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/theme/stock.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/utils/trip_calculator.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/core/widgets/punched_ticket.dart';
import 'package:biyahe_meter/features/fare/fare_matrix_provider.dart';
import 'package:biyahe_meter/features/fare/ride_picker.dart';
import 'package:biyahe_meter/features/history/history_screen.dart';
import 'package:biyahe_meter/features/map/map_widget.dart';
import 'package:biyahe_meter/features/meter/meter_provider.dart';
import 'package:biyahe_meter/features/meter/widgets/rolling_fare.dart';
import 'package:biyahe_meter/features/meter/widgets/trip_summary_sheet.dart';
import 'package:biyahe_meter/features/settings/settings_screen.dart';
import 'package:biyahe_meter/features/split/barkada_provider.dart';
import 'package:biyahe_meter/features/split/fare_split.dart';
import 'package:biyahe_meter/services/sos_service.dart';

/// The map, with the ride's signboard hung at the top and its ticket at the
/// bottom.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _sheet = DraggableScrollableController();

  /// Redraws the clock and the GPS note between fixes while a trip runs.
  Timer? _tick;

  static const _min = 0.12, _max = 0.90;

  /// Where the ticket rests. One list kept across rebuilds: a new list counts
  /// as a change, and the sheet then snaps back under your finger on every GPS
  /// update.
  List<double> _rest = const [0.42];

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && context.read<MeterProvider>().isRunning) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _sheet.dispose();
    super.dispose();
  }

  Future<void> _settle(double size) async {
    if (!_sheet.isAttached) return;
    await _sheet.animateTo(
      size,
      duration: AppTheme.motion(context, const Duration(milliseconds: 320)),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _start(MeterProvider meter) async =>
      _explain(await meter.startTrip());

  Future<void> _resume(MeterProvider meter) async =>
      _explain(await meter.resumeTrip());

  Future<void> _stop(MeterProvider meter) async {
    meter.stopTrip();
    final next = await showTripSummarySheet(context);
    if (next == TripNext.finish) meter.resetTrip();
    if (next == TripNext.resume) await _resume(meter);
  }

  Future<void> _discard(MeterProvider meter) async {
    final ok = await confirm(
      context,
      title: 'Clear this trip?',
      body: 'The fare, distance and route go back to zero.',
      action: 'Clear trip',
    );
    if (ok) meter.resetTrip();
  }

  /// Says why the meter didn't start, with the way to fix it.
  void _explain(TripBlocker? blocker) {
    if (blocker == null || !mounted) return;
    final (title, body) = switch (blocker) {
      TripBlocker.locationOff => (
        'Turn on location',
        'Biyahe Meter measures your trip with GPS, and location is off on '
            'this phone.',
      ),
      TripBlocker.permissionDenied => (
        'Allow location to start',
        'The fare comes from the distance you ride. Your location stays on '
            'this phone.',
      ),
      TripBlocker.permissionDeniedForever => (
        'Location is blocked',
        kIsWeb
            ? 'Allow location for this site in your browser’s settings, then '
                  'start the trip again.'
            : 'Allow location for Biyahe Meter in Settings, then start the '
                  'trip again.',
      ),
    };
    final canOpenSettings = !kIsWeb && blocker != TripBlocker.permissionDenied;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(canOpenSettings ? 'Not now' : 'OK'),
          ),
          if (canOpenSettings)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                blocker == TripBlocker.locationOff
                    ? Geolocator.openLocationSettings()
                    : Geolocator.openAppSettings();
              },
              child: const Text('Open settings'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meter = context.watch<MeterProvider>();
    final mq = MediaQuery.of(context);
    final wide = mq.size.width >= 700;
    // The fare has to fit whole; past this, the rest of the app still grows.
    final scaler = mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.3);
    final grow = (scaler.scale(16) / 16 - 1).clamp(0.0, 0.3);
    final peekHeight = 352 + 190 * grow + mq.padding.bottom;
    final peek = (peekHeight / mq.size.height).clamp(0.30, 0.72);
    if (_rest.single != peek) _rest = [peek];
    final print = Print.of(context, meter.activePreset.stock);

    final sheet = DraggableScrollableSheet(
      // A new peek (rotation, larger text) needs a new resting height.
      key: ValueKey(peek),
      controller: _sheet,
      initialChildSize: peek,
      minChildSize: _min,
      maxChildSize: _max,
      snap: true,
      shouldCloseOnMinExtent: false,
      snapSizes: _rest,
      builder: (context, scroll) => _FareTicket(
        scroll: scroll,
        meter: meter,
        colors: print,
        onStart: () {
          _settle(peek);
          _start(meter);
        },
        onStop: () {
          _settle(peek);
          _stop(meter);
        },
        onResume: () {
          _settle(peek);
          _resume(meter);
        },
        onDiscard: () => _discard(meter),
      ),
    );

    return MediaQuery(
      data: mq.copyWith(textScaler: scaler),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            MapWidget(bottomInset: wide ? 0 : peekHeight, colors: print),
            Positioned(
              top: mq.padding.top + 10,
              left: 12,
              right: 12,
              child: _TopRow(stock: meter.activePreset.stock),
            ),
            if (wide)
              Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 24),
                  child: SizedBox(width: 420, child: sheet),
                ),
              )
            else
              sheet,
          ],
        ),
      ),
    );
  }
}

// ── Over the map ────────────────────────────────────────────────

class _TopRow extends StatelessWidget {
  final Stock stock;
  const _TopRow({required this.stock});

  @override
  Widget build(BuildContext context) {
    final night = AppTheme.isDark(context);
    final fill = night ? Print.bottleLit : Print.bottle;
    void open(Widget screen) => Navigator.of(
      context,
    ).push(CupertinoPageRoute<void>(builder: (_) => screen));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: RideSign(stock: stock),
          ),
        ),
        const SizedBox(width: 12),
        SquareKey(
          icon: CupertinoIcons.tickets,
          tooltip: 'Past trips',
          fill: fill,
          ink: stock.color,
          onPressed: () => open(const HistoryScreen()),
        ),
        const SizedBox(width: 8),
        SquareKey(
          icon: CupertinoIcons.gear_alt,
          tooltip: 'Settings',
          fill: fill,
          ink: stock.color,
          onPressed: () => open(const SettingsScreen()),
        ),
      ],
    );
  }
}

/// The board in the windshield that says which ride this is. Lit at night.
class RideSign extends StatelessWidget {
  final Stock stock;
  const RideSign({super.key, required this.stock});

  @override
  Widget build(BuildContext context) {
    final night = AppTheme.isDark(context);
    final fill = night ? stock.color : Print.bottle;
    final ink = night ? Print.bottle : stock.color;
    final sign = context.watch<MeterProvider>().activePreset.sign;
    return Semantics(
      button: true,
      label: 'Ride: $sign. Change ride',
      excludeSemantics: true,
      child: Material(
        color: fill,
        borderRadius: BorderRadius.circular(AppTheme.corner),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            tapFeedback();
            pickRide(context);
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedSwitcher(
                      duration: AppTheme.motion(
                        context,
                        const Duration(milliseconds: 200),
                      ),
                      child: Text(
                        sign,
                        key: ValueKey(sign),
                        style: AppTheme.stencil(27, color: ink),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(CupertinoIcons.chevron_down, size: 18, color: ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── The ticket ──────────────────────────────────────────────────

class _FareTicket extends StatelessWidget {
  final ScrollController scroll;
  final MeterProvider meter;
  final Print colors;
  final VoidCallback onStart, onStop, onResume, onDiscard;

  const _FareTicket({
    required this.scroll,
    required this.meter,
    required this.colors,
    required this.onStart,
    required this.onStop,
    required this.onResume,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: colors.paper),
      duration: AppTheme.motion(context, const Duration(milliseconds: 260)),
      builder: (context, paper, child) => PunchedTicket(
        km: meter.distanceKm,
        includedKm: meter.activePreset.includedKm,
        colors: Print(paper ?? colors.paper, colors.ink),
        elevation: 10,
        child: child!,
      ),
      child: CustomScrollView(
        controller: scroll,
        slivers: [
          // Room for the punch marks, which stay put while the rest scrolls.
          SliverPersistentHeader(
            pinned: true,
            delegate: _MarksRoom(colors.paper),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, bottom + 20),
            sliver: SliverList.list(
              children: [
                _FareLine(meter: meter, colors: colors),
                const SizedBox(height: 10),
                _TripLine(meter: meter, colors: colors),
                const SizedBox(height: 14),
                _MainButtons(
                  meter: meter,
                  colors: colors,
                  onStart: onStart,
                  onStop: onStop,
                  onResume: onResume,
                ),
                const SizedBox(height: 10),
                _WhoPays(colors: colors),
                SizedBox(height: bottom + 14),
                _Details(meter: meter, colors: colors, onDiscard: onDiscard),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MarksRoom extends SliverPersistentHeaderDelegate {
  _MarksRoom(this.paper);
  final Color paper;

  @override
  double get minExtent => PunchLayout.height;
  @override
  double get maxExtent => PunchLayout.height;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) =>
      ColoredBox(color: paper, child: const SizedBox.expand());

  @override
  bool shouldRebuild(_MarksRoom old) => old.paper != paper;
}

class _FareLine extends StatelessWidget {
  final MeterProvider meter;
  final Print colors;
  const _FareLine({required this.meter, required this.colors});

  /// What the number is right now, or why it isn't moving.
  String _caption(BarkadaProvider barkada) {
    final last = meter.lastUpdateTime;
    if (meter.isRunning && last == null) return 'Looking for GPS…';
    if (meter.isRunning &&
        meter.currentSpeed >= TripCalculator.waitingSpeedThreshold &&
        DateTime.now().difference(last!).inSeconds > 20) {
      return 'No GPS here. The fare catches up when it’s back.';
    }
    if (barkada.riding) {
      final n = barkada.count;
      return meter.activePreset.perPassenger
          ? '${money(meter.totalFare * n)} for all $n of you'
          : '${money(meter.totalFare / n)} each, for $n';
    }
    final state = meter.isRunning
        ? 'Estimated fare so far'
        : meter.canResumeTrip
        ? 'Trip paused'
        : 'Starting fare';
    return meter.discountEnabled ? '$state, 20% off' : state;
  }

  @override
  Widget build(BuildContext context) {
    final fare = meter.totalFare.toStringAsFixed(2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Estimated fare $fare pesos',
          excludeSemantics: true,
          child: SizedBox(
            height: 80,
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              // Sized by the box, not by the text setting.
              child: MediaQuery.withNoTextScaling(
                child: RollingFare(
                  text: '₱$fare',
                  style: AppTheme.stencil(92, color: colors.ink),
                ),
              ),
            ),
          ),
        ),
        Text(
          _caption(context.watch<BarkadaProvider>()),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: colors.ink,
            fontFeatures: AppTheme.tabular,
          ),
        ),
      ],
    );
  }
}

/// Before the trip: what it will cost. During: what it's made of.
class _TripLine extends StatelessWidget {
  final MeterProvider meter;
  final Print colors;
  const _TripLine({required this.meter, required this.colors});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final preset = meter.activePreset;
    final started = meter.isRunning || meter.canResumeTrip;

    Widget cell(String value, String unit) => Text.rich(
      TextSpan(
        text: value,
        style: const TextStyle(fontWeight: FontWeight.w700),
        children: [
          TextSpan(
            text: ' $unit',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ],
      ),
      style: text.titleMedium?.copyWith(
        color: colors.ink,
        fontSize: 18,
        fontFeatures: AppTheme.tabular,
      ),
    );

    return Container(
      constraints: BoxConstraints(
        minHeight: MediaQuery.textScalerOf(context).scale(50),
      ),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(color: colors.ink, width: 1.5),
        ),
      ),
      child: started
          ? FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  cell(meter.distanceKm.toStringAsFixed(2), 'km'),
                  const SizedBox(width: 26),
                  cell('${meter.tripDuration?.inMinutes ?? 0}', 'min'),
                  if (preset.waitingPerMinute > 0) ...[
                    const SizedBox(width: 26),
                    cell(
                      '${meter.waitingMinutes.floor()}',
                      'min waiting',
                    ),
                  ],
                ],
              ),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Text(
                preset.rateLine(
                  base: meter.baseFare,
                  gasPrice: meter.gasPricePerLiter,
                  kmPerLiter: meter.kmPerLiter,
                ),
                style: text.bodyMedium?.copyWith(
                  color: colors.ink,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
    );
  }
}

class _MainButtons extends StatelessWidget {
  final MeterProvider meter;
  final Print colors;
  final VoidCallback onStart, onStop, onResume;

  const _MainButtons({
    required this.meter,
    required this.colors,
    required this.onStart,
    required this.onStop,
    required this.onResume,
  });

  @override
  Widget build(BuildContext context) {
    if (meter.isRunning) {
      return SolidButton(
        label: 'Stop trip',
        icon: CupertinoIcons.stop_fill,
        fill: AppTheme.stamp,
        on: Colors.white,
        onPressed: onStop,
      );
    }
    if (meter.canResumeTrip) {
      return Row(
        children: [
          Expanded(
            child: SolidButton(
              label: 'Resume',
              fill: colors.ink,
              on: colors.paper,
              onPressed: onResume,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: LineButton(
              label: 'Finish trip',
              ink: colors.ink,
              onPressed: onStop,
            ),
          ),
        ],
      );
    }
    return SolidButton(
      label: 'Start trip',
      fill: colors.ink,
      on: colors.paper,
      onPressed: onStart,
    );
  }
}

class _WhoPays extends StatelessWidget {
  final Print colors;
  const _WhoPays({required this.colors});

  @override
  Widget build(BuildContext context) {
    final barkada = context.watch<BarkadaProvider>();
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          InkTabs<bool>(
            options: const {false: 'Solo', true: 'Barkada'},
            value: barkada.riding,
            onChanged: barkada.setRiding,
            ink: colors.ink,
          ),
          const Spacer(),
          if (barkada.riding)
            CountStepper(
              count: barkada.count,
              min: FareSplit.minRiders,
              max: FareSplit.maxRiders,
              noun: 'people',
              onChanged: barkada.setCount,
              ink: colors.ink,
            ),
        ],
      ),
    );
  }
}

/// Below the fold: how the fare adds up, and what else you may need mid-ride.
class _Details extends StatelessWidget {
  final MeterProvider meter;
  final Print colors;
  final VoidCallback onDiscard;

  const _Details({
    required this.meter,
    required this.colors,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final matrix = context.watch<FareMatrixProvider>();
    final b = meter.lastBreakdown;
    final p = meter.activePreset;
    final ink = colors.ink, rule = colors.rule;

    Widget heading(String s) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 4),
      child: Text(s, style: text.titleLarge?.copyWith(color: ink)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('How it adds up'),
        if (b != null) ...[
          LedgerRow(
            p.includedKm > 0
                ? 'Minimum fare'
                : p.isFuelBased
                ? 'Starting fare'
                : 'Flagdown',
            money(b.flagdown),
            note: p.includedKm > 0
                ? 'Covers the first ${plain(p.includedKm)} km'
                : null,
            ink: ink,
            rule: rule,
          ),
          LedgerRow(
            p.isFuelBased ? 'Gas' : 'Distance',
            money(b.distanceFare),
            note: p.isFuelBased
                ? '${TripCalculator.estimateFuelLiters(distanceKm: meter.distanceKm, kmPerLiter: meter.kmPerLiter).toStringAsFixed(2)} L at ${rate(meter.gasPricePerLiter)}'
                : '${(meter.distanceKm - p.includedKm).clamp(0, double.infinity).toStringAsFixed(2)} km at ${rate(p.ratePerKm)}',
            ink: ink,
            rule: rule,
          ),
          if (p.waitingPerMinute > 0)
            LedgerRow(
              'Waiting',
              money(b.waitingFare),
              note:
                  '${meter.waitingMinutes.toStringAsFixed(1)} min at ${rate(p.waitingPerMinute)}',
              ink: ink,
              rule: rule,
            ),
          if (b.discountAmount > 0)
            LedgerRow(
              '20% off',
              '−${money(b.discountAmount)}',
              ink: ink,
              rule: rule,
            ),
        ],
        SwitchRow(
          label: 'Senior, PWD or student',
          note: 'Takes 20% off this fare',
          value: matrix.discountEnabled,
          onChanged: (v) {
            matrix.setDiscountEnabled(v);
            meter.applyFareMatrix(matrix);
          },
          ink: ink,
          paper: colors.paper,
          rule: rule,
        ),
        if (p.isFuelBased) ...[
          NumberRow(
            label: 'Gas price',
            prefix: '₱',
            suffix: '/L',
            value: meter.gasPricePerLiter,
            onChanged: (v) => meter.gasPricePerLiter = v,
            ink: ink,
            rule: rule,
          ),
          NumberRow(
            label: 'Fuel economy',
            suffix: 'km/L',
            value: meter.kmPerLiter,
            onChanged: (v) => meter.kmPerLiter = v,
            ink: ink,
            rule: rule,
          ),
        ],
        heading('On the road'),
        ActionRow(
          icon: CupertinoIcons.location,
          label: 'Share my trip',
          note:
              'Send your location and fare to someone you trust. Not an '
              'emergency service.',
          ink: ink,
          rule: rule,
          onTap: () => context.read<SosService>().shareLiveRoute(
            position: meter.currentPosition,
            isRunning: meter.isRunning,
            totalFare: meter.totalFare,
            distanceKm: meter.distanceKm,
            presetName: p.sign,
          ),
        ),
        ActionRow(
          icon: CupertinoIcons.phone,
          label: 'Call 911',
          note: 'Philippine national emergency hotline',
          ink: ink,
          rule: rule,
          last: true,
          onTap: () => launchUrl(Uri(scheme: 'tel', path: '911')),
        ),
        if (meter.canResumeTrip)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onDiscard,
              style: TextButton.styleFrom(
                foregroundColor: ink,
                padding: EdgeInsets.zero,
              ),
              child: const Text(
                'Clear this trip',
                style: TextStyle(decoration: TextDecoration.underline),
              ),
            ),
          ),
      ],
    );
  }
}
