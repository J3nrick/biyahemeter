import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:biyahe_meter/core/brand/ride_icon.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/utils/trip_calculator.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/core/widgets/navy_panel.dart';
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

/// The map, with the ride at the top and its fare in a sheet at the bottom.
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

  /// Where the sheet rests. One list kept across rebuilds: a new list counts
  /// as a change, and the sheet then snaps back under your finger on every GPS
  /// update.
  List<double> _rest = const [0.5];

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
    final compact = mq.size.height < 700;
    final peekHeight =
        (compact ? 352 : 384) + 150 * grow + math.max(mq.padding.bottom, 8);
    final peek = (peekHeight / mq.size.height).clamp(0.30, 0.80);
    if (_rest.single != peek) _rest = [peek];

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
      builder: (context, scroll) => _FareSheet(
        scroll: scroll,
        meter: meter,
        compact: compact,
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
            MapWidget(bottomInset: wide ? 0 : peekHeight),
            Positioned(
              top: mq.padding.top + 10,
              left: 14,
              right: 14,
              child: const _TopRow(),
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
  const _TopRow();

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(
      context,
    ).push(CupertinoPageRoute<void>(builder: (_) => screen));

    return Row(
      children: [
        const Expanded(
          child: Align(alignment: Alignment.centerLeft, child: RidePill()),
        ),
        const SizedBox(width: 12),
        RoundKey(
          icon: CupertinoIcons.clock,
          tooltip: 'Past trips',
          onPressed: () => open(const HistoryScreen()),
        ),
        const SizedBox(width: 10),
        RoundKey(
          icon: CupertinoIcons.gear_alt,
          tooltip: 'Settings',
          onPressed: () => open(const SettingsScreen()),
        ),
      ],
    );
  }
}

/// Which ride the fare is for; opens the list to change it.
class RidePill extends StatelessWidget {
  const RidePill({super.key});

  @override
  Widget build(BuildContext context) {
    final preset = context.watch<MeterProvider>().activePreset;
    return Semantics(
      button: true,
      label: 'Ride: ${preset.sign}. Change ride',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(23),
          boxShadow: AppTheme.liftOf(context),
        ),
        child: Material(
          color: AppTheme.cardOf(context),
          borderRadius: BorderRadius.circular(23),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              tapFeedback();
              pickRide(context);
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RideIcon(
                    preset.id,
                    color: AppTheme.accentOf(context),
                    height: 24,
                  ),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      preset.sign,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Icon(
                    CupertinoIcons.chevron_down,
                    size: 14,
                    color: AppTheme.mutedOf(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── The sheet ───────────────────────────────────────────────────

class _FareSheet extends StatelessWidget {
  final ScrollController scroll;
  final MeterProvider meter;
  final bool compact;
  final VoidCallback onStart, onStop, onResume, onDiscard;

  const _FareSheet({
    required this.scroll,
    required this.meter,
    required this.compact,
    required this.onStart,
    required this.onStop,
    required this.onResume,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    final bottom = math.max(MediaQuery.paddingOf(context).bottom, 8.0);
    final gap = SizedBox(height: compact ? 11 : 14);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.cardOf(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navy.withValues(alpha: 0.18),
            blurRadius: 40,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: CustomScrollView(
          controller: scroll,
          slivers: [
            SliverPersistentHeader(
              pinned: true,
              delegate: _Handle(AppTheme.cardOf(context), AppTheme.isDark(context)),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 24),
              sliver: SliverList.list(
                children: [
                  _FarePanel(meter: meter, compact: compact),
                  gap,
                  _Facts(meter: meter),
                  gap,
                  _MainButtons(
                    meter: meter,
                    onStart: onStart,
                    onStop: onStop,
                    onResume: onResume,
                  ),
                  const SizedBox(height: 10),
                  const _WhoPays(),
                  SizedBox(height: bottom + 10),
                  _Details(meter: meter, onDiscard: onDiscard),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The grab handle; stays put while the rest scrolls under it.
class _Handle extends SliverPersistentHeaderDelegate {
  _Handle(this.color, this.dark);
  final Color color;
  final bool dark;

  @override
  double get minExtent => 24;
  @override
  double get maxExtent => 24;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) => ColoredBox(
    color: color,
    child: Align(
      alignment: const Alignment(0, -0.2),
      child: Container(
        width: 36,
        height: 5,
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF454D5E) : const Color(0xFFCDD2DB),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    ),
  );

  @override
  bool shouldRebuild(_Handle old) => old.color != color;
}

/// The fare, on the app's one rich surface.
class _FarePanel extends StatelessWidget {
  final MeterProvider meter;
  final bool compact;
  const _FarePanel({required this.meter, required this.compact});

  bool get _finding => meter.isRunning && meter.lastUpdateTime == null;

  bool get _lost =>
      meter.isRunning &&
      !_finding &&
      meter.currentSpeed >= TripCalculator.waitingSpeedThreshold &&
      DateTime.now().difference(meter.lastUpdateTime!).inSeconds > 20;

  /// What the number means right now, or why it isn't moving.
  String _caption(BarkadaProvider barkada) {
    if (_finding) return 'It starts counting when GPS is found';
    if (_lost) return 'The fare catches up when GPS is back';
    final p = meter.activePreset;
    if (barkada.riding) {
      final n = barkada.count;
      return p.perPassenger
          ? '${money(meter.totalFare * n)} for all $n of you'
          : '${money(meter.totalFare / n)} each for $n';
    }
    final off = meter.discountEnabled ? ', 20% off' : '';
    if (meter.isRunning || meter.canResumeTrip) {
      return p.isFuelBased
          ? 'Gas at ${rate(meter.gasPricePerLiter)} per liter$off'
          : '${rate(p.ratePerKm)} per km$off';
    }
    return '${p.includedKm > 0 ? 'Minimum fare' : 'Starting fare'}'
        '${p.perPassenger ? ', each passenger' : ''}$off';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fare = meter.totalFare.toStringAsFixed(2);
    final live = meter.isRunning && !_finding && !_lost;
    final state = _finding
        ? 'Finding GPS'
        : _lost
        ? 'No GPS'
        : meter.isRunning
        ? 'Live'
        : meter.canResumeTrip
        ? 'Paused'
        : 'Ready';
    final small = text.labelMedium?.copyWith(color: NavyPanel.soft);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.panel),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navy.withValues(alpha: 0.22),
            blurRadius: 20,
            spreadRadius: -4,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: NavyPanel(
        padding: EdgeInsets.fromLTRB(20, compact ? 13 : 16, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Estimated fare', style: small)),
                _Lamp(on: live),
                const SizedBox(width: 7),
                Text(
                  state,
                  style: small?.copyWith(color: Colors.white),
                ),
              ],
            ),
            SizedBox(height: compact ? 5 : 8),
            Semantics(
              label: 'Estimated fare $fare pesos',
              excludeSemantics: true,
              child: SizedBox(
                height: compact ? 56 : 64,
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  // Sized by the box, not by the text setting.
                  child: MediaQuery.withNoTextScaling(
                    child: RollingFare(
                      text: '₱$fare',
                      style: AppTheme.figure(
                        compact ? 56 : 64,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              _caption(context.watch<BarkadaProvider>()),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleMedium?.copyWith(
                color: NavyPanel.soft,
                fontFeatures: AppTheme.tabular,
              ),
            ),
            SizedBox(height: compact ? 9 : 13),
            RoadGauge(km: meter.distanceKm, live: live),
          ],
        ),
      ),
    );
  }
}

/// Lit while the fare is being measured.
class _Lamp extends StatelessWidget {
  final bool on;
  const _Lamp({required this.on});

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: on ? AppTheme.cyan : const Color(0x80FFFFFF),
      boxShadow: on
          ? const [BoxShadow(color: AppTheme.cyan, blurRadius: 9)]
          : null,
    ),
  );
}

/// Before the trip: what it will cost. During: what it's made of.
class _Facts extends StatelessWidget {
  final MeterProvider meter;
  const _Facts({required this.meter});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = meter.activePreset;
    final cells = meter.isRunning || meter.canResumeTrip
        ? [
            (meter.distanceKm.toStringAsFixed(2), 'km'),
            ('${meter.tripDuration?.inMinutes ?? 0}', 'min'),
            if (p.waitingPerMinute > 0)
              ('${meter.waitingMinutes.floor()}', 'min waiting'),
          ]
        : p.rates(
            base: meter.baseFare,
            gasPrice: meter.gasPricePerLiter,
            kmPerLiter: meter.kmPerLiter,
          );

    Widget fit(Widget child) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: child,
    );
    return SizedBox(
      // Fixed, so starting a trip doesn't nudge the buttons.
      height: MediaQuery.textScalerOf(context).scale(41) + 1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (value, unit)) in cells.indexed) ...[
            if (i > 0)
              VerticalDivider(
                width: 1,
                thickness: 1,
                indent: 3,
                endIndent: 3,
                color: AppTheme.ruleOf(context),
              ),
            Expanded(
              child: MergeSemantics(
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 6 : 16, right: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      fit(
                        Text(
                          value,
                          style: AppTheme.figure(
                            20,
                            color: AppTheme.inkOf(context),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      fit(Text(unit, style: text.labelSmall)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MainButtons extends StatelessWidget {
  final MeterProvider meter;
  final VoidCallback onStart, onStop, onResume;

  const _MainButtons({
    required this.meter,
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
        fill: AppTheme.dangerFillOf(context),
        on: AppTheme.dangerOf(context),
        onPressed: onStop,
      );
    }
    if (meter.canResumeTrip) {
      return Row(
        children: [
          Expanded(
            child: SoftButton(label: 'Finish trip', onPressed: onStop),
          ),
          const SizedBox(width: 10),
          Expanded(child: SolidButton(label: 'Resume', onPressed: onResume)),
        ],
      );
    }
    return SolidButton(label: 'Start trip', onPressed: onStart);
  }
}

class _WhoPays extends StatelessWidget {
  const _WhoPays();

  @override
  Widget build(BuildContext context) {
    final barkada = context.watch<BarkadaProvider>();
    return Row(
      children: [
        Expanded(
          child: Segments<bool>(
            options: const {false: 'Solo', true: 'Barkada'},
            value: barkada.riding,
            onChanged: barkada.setRiding,
          ),
        ),
        AnimatedSize(
          duration: AppTheme.motion(context, const Duration(milliseconds: 220)),
          curve: Curves.easeOutCubic,
          alignment: Alignment.centerLeft,
          child: barkada.riding
              ? Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: CountStepper(
                    count: barkada.count,
                    min: FareSplit.minRiders,
                    max: FareSplit.maxRiders,
                    noun: 'people',
                    onChanged: barkada.setCount,
                  ),
                )
              : const SizedBox(height: 46),
        ),
      ],
    );
  }
}

/// Below the fold: how the fare adds up, and what else you may need mid-ride.
class _Details extends StatelessWidget {
  final MeterProvider meter;
  final VoidCallback onDiscard;

  const _Details({required this.meter, required this.onDiscard});

  @override
  Widget build(BuildContext context) {
    final matrix = context.watch<FareMatrixProvider>();
    final b = meter.lastBreakdown;
    final p = meter.activePreset;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Group(
          title: 'How it adds up',
          onCard: true,
          children: [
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
              ),
              LedgerRow(
                p.isFuelBased ? 'Gas' : 'Distance',
                money(b.distanceFare),
                note: p.isFuelBased
                    ? '${TripCalculator.estimateFuelLiters(distanceKm: meter.distanceKm, kmPerLiter: meter.kmPerLiter).toStringAsFixed(2)} L at ${rate(meter.gasPricePerLiter)}'
                    : '${(meter.distanceKm - p.includedKm).clamp(0, double.infinity).toStringAsFixed(2)} km at ${rate(p.ratePerKm)}',
              ),
              if (p.waitingPerMinute > 0)
                LedgerRow(
                  'Waiting',
                  money(b.waitingFare),
                  note:
                      '${meter.waitingMinutes.toStringAsFixed(1)} min at ${rate(p.waitingPerMinute)}',
                ),
              if (b.discountAmount > 0)
                LedgerRow('20% off', '−${money(b.discountAmount)}'),
            ],
            SwitchRow(
              label: 'Senior, PWD or student',
              note: 'Takes 20% off this fare',
              value: matrix.discountEnabled,
              onChanged: (v) {
                matrix.setDiscountEnabled(v);
                meter.applyFareMatrix(matrix);
              },
            ),
            if (p.isFuelBased) ...[
              NumberRow(
                label: 'Gas price',
                prefix: '₱',
                suffix: '/L',
                value: meter.gasPricePerLiter,
                onChanged: (v) => meter.gasPricePerLiter = v,
              ),
              NumberRow(
                label: 'Fuel economy',
                suffix: 'km/L',
                value: meter.kmPerLiter,
                onChanged: (v) => meter.kmPerLiter = v,
              ),
            ],
          ],
        ),
        Group(
          title: 'On the road',
          onCard: true,
          indent: ActionRow.indent,
          children: [
            ActionRow(
              icon: CupertinoIcons.location,
              label: 'Share my trip',
              note:
                  'Send your location and fare to someone you trust. Not an '
                  'emergency service.',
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
              onTap: () => launchUrl(Uri(scheme: 'tel', path: '911')),
            ),
          ],
        ),
        if (meter.canResumeTrip)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: TextButton(
              onPressed: onDiscard,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.dangerOf(context),
              ),
              child: const Text('Clear this trip'),
            ),
          ),
      ],
    );
  }
}
