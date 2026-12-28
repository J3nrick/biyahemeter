import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/theme/theme_provider.dart';
import 'package:biyahe_meter/features/fare/fare_matrix_provider.dart';
import 'package:biyahe_meter/features/history/analytics_screen.dart';
import 'package:biyahe_meter/features/history/history_provider.dart';
import 'package:biyahe_meter/features/map/map_widget.dart';
import 'package:biyahe_meter/features/meter/meter_provider.dart';
import 'package:biyahe_meter/features/meter/widgets/glass_card.dart';
import 'package:biyahe_meter/features/meter/widgets/premium_buttons.dart';
import 'package:biyahe_meter/features/meter/widgets/trip_summary_sheet.dart';
import 'package:biyahe_meter/features/split/barkada_provider.dart';
import 'package:biyahe_meter/features/split/split_screen.dart';
import 'package:biyahe_meter/services/map_cache_service.dart';
import 'package:biyahe_meter/services/sos_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late TextEditingController _kmController;
  late TextEditingController _gasController;
  late TextEditingController _baseFareController;
  bool _editingKm = false;
  bool _editingGas = false;
  bool _editingBase = false;
  final FocusNode _kmFocus = FocusNode();
  final FocusNode _gasFocus = FocusNode();
  final FocusNode _baseFareFocus = FocusNode();

  final DraggableScrollableController _sheetController =
      DraggableScrollableController();

  static const double _snapMin = 0.12;
  static const double _snapMid = 0.60;
  static const double _snapMax = 0.90;

  /// Resting height: tall enough for the fare, the main button and the rider
  /// picker on any phone, instead of a fixed share of the screen.
  double _snapPeek = 0.40;

  bool _isCompactSheet = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mq = MediaQuery.of(context);
    _snapPeek = ((338 + mq.padding.bottom) / mq.size.height).clamp(0.30, 0.56);
  }

  @override
  void initState() {
    super.initState();
    final meter = context.read<MeterProvider>();
    _kmController = TextEditingController(
      text: meter.kmPerLiter.toStringAsFixed(1),
    );
    _gasController = TextEditingController(
      text: meter.gasPricePerLiter.toStringAsFixed(2),
    );
    _baseFareController = TextEditingController(
      text: meter.baseFare.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _sheetController.dispose();
    _kmController.dispose();
    _gasController.dispose();
    _baseFareController.dispose();
    _kmFocus.dispose();
    _gasFocus.dispose();
    _baseFareFocus.dispose();
    super.dispose();
  }

  void _syncControllersFromMeter(MeterProvider meter) {
    if (!_editingKm) {
      _kmController.text = meter.kmPerLiter.toStringAsFixed(1);
    }
    if (!_editingGas) {
      _gasController.text = meter.gasPricePerLiter.toStringAsFixed(2);
    }
    if (!_editingBase) {
      _baseFareController.text = meter.baseFare.toStringAsFixed(2);
    }
  }

  void _saveKm(MeterProvider meter) {
    final val = double.tryParse(_kmController.text);
    if (val != null && val > 0) meter.kmPerLiter = val;
    _kmFocus.unfocus();
    setState(() => _editingKm = false);
  }

  void _saveGas(MeterProvider meter) {
    final val = double.tryParse(_gasController.text);
    if (val != null && val > 0) meter.gasPricePerLiter = val;
    _gasFocus.unfocus();
    setState(() => _editingGas = false);
  }

  void _saveBase(MeterProvider meter) {
    final val = double.tryParse(_baseFareController.text);
    if (val != null && val >= 0) meter.baseFare = val;
    _baseFareFocus.unfocus();
    setState(() => _editingBase = false);
  }

  Future<void> _expandSheet([double size = _snapMid]) async {
    if (!_sheetController.isAttached) return;
    await _sheetController.animateTo(
      size.clamp(_snapMin, _snapMax),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _onPrimaryAction(MeterProvider meter) async {
    _expandSheet(_snapPeek);
    if (meter.isRunning) {
      meter.stopTrip();
      final next = await showTripSummarySheet(context);
      if (next == TripNext.finish) meter.resetTrip();
      if (next == TripNext.resume) await _resume(meter);
      return;
    }
    if (meter.canResumeTrip) {
      await _resume(meter);
    } else {
      _explain(await meter.startTrip());
    }
  }

  Future<void> _resume(MeterProvider meter) async =>
      _explain(await meter.resumeTrip());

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
    final canOpenSettings =
        !kIsWeb && blocker != TripBlocker.permissionDenied;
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

  Future<void> _openSettingsSheet(MeterProvider meter) async {
    _syncControllersFromMeter(meter);
    await _expandSheet(_snapPeek);
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return _SettingsBottomSheet(
                meter: meter,
                kmController: _kmController,
                gasController: _gasController,
                baseFareController: _baseFareController,
                kmFocus: _kmFocus,
                gasFocus: _gasFocus,
                baseFareFocus: _baseFareFocus,
                editingKm: _editingKm,
                editingGas: _editingGas,
                editingBase: _editingBase,
                onEditKm: () {
                  if (_editingGas) _saveGas(meter);
                  if (_editingBase) _saveBase(meter);
                  setState(() => _editingKm = true);
                  setModalState(() {});
                  Future.delayed(
                    const Duration(milliseconds: 50),
                    _kmFocus.requestFocus,
                  );
                },
                onEditGas: () {
                  if (_editingKm) _saveKm(meter);
                  if (_editingBase) _saveBase(meter);
                  setState(() => _editingGas = true);
                  setModalState(() {});
                  Future.delayed(
                    const Duration(milliseconds: 50),
                    _gasFocus.requestFocus,
                  );
                },
                onEditBase: () {
                  if (_editingKm) _saveKm(meter);
                  if (_editingGas) _saveGas(meter);
                  setState(() => _editingBase = true);
                  setModalState(() {});
                  Future.delayed(
                    const Duration(milliseconds: 50),
                    _baseFareFocus.requestFocus,
                  );
                },
                onSaveKm: () {
                  _saveKm(meter);
                  setModalState(() {});
                },
                onSaveGas: () {
                  _saveGas(meter);
                  setModalState(() {});
                },
                onSaveBase: () {
                  _saveBase(meter);
                  setModalState(() {});
                },
              );
            },
          ),
        );
      },
    );

    if (_editingKm) _saveKm(meter);
    if (_editingGas) _saveGas(meter);
    if (_editingBase) _saveBase(meter);
  }

  @override
  Widget build(BuildContext context) {
    final meter = context.watch<MeterProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final mq = MediaQuery.of(context);
    final isNarrow = mq.size.width <= 393;
    final isWide = mq.size.width >= 700;
    final textScaler = mq.textScaler.clamp(
      minScaleFactor: 0.85,
      maxScaleFactor: 1.25,
    );

    return MediaQuery(
      data: mq.copyWith(textScaler: textScaler),
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const MapWidget(),
            _TopStatusBar(meter: meter),
            NotificationListener<DraggableScrollableNotification>(
              onNotification: (notification) {
                final isCompact = notification.extent < _snapPeek + 0.07;
                if (isCompact != _isCompactSheet) {
                  setState(() => _isCompactSheet = isCompact);
                }
                return false;
              },
              child: DraggableScrollableSheet(
                controller: _sheetController,
                initialChildSize: _snapPeek,
                minChildSize: _snapMin,
                maxChildSize: _snapMax,
                snap: true,
                shouldCloseOnMinExtent: false,
                snapSizes: [_snapPeek, if (_snapMid > _snapPeek) _snapMid],
                builder: (context, scrollController) {
                  return _DashboardSheet(
                    scrollController: scrollController,
                    meter: meter,
                    themeProvider: themeProvider,
                    isNarrow: isNarrow,
                    isWide: isWide,
                    isCompact: _isCompactSheet,
                    onExpand: _expandSheet,
                    onOpenSettings: () => _openSettingsSheet(meter),
                    onPrimaryAction: () => _onPrimaryAction(meter),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Floating top status strip ───────────────────────────────────

class _TopStatusBar extends StatelessWidget {
  final MeterProvider meter;

  const _TopStatusBar({required this.meter});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final width = MediaQuery.sizeOf(context).width;
    final muted = AppTheme.mutedOf(context);
    final primary = Theme.of(context).colorScheme.primary;
    final danger = AppTheme.dangerOf(context);

    final gpsLive =
        meter.lastUpdateTime != null &&
        DateTime.now().difference(meter.lastUpdateTime!).inSeconds < 30;
    final hasFix = meter.currentPosition != null;

    String tripLabel;
    Color tripColor;
    if (meter.isRunning) {
      tripLabel = 'Live';
      tripColor = primary;
    } else if (meter.canResumeTrip) {
      tripLabel = 'Paused';
      tripColor = muted;
    } else {
      tripLabel = 'Idle';
      tripColor = muted;
    }

    final mapControlsReserve = width < 380 ? 64.0 : 72.0;

    return Positioned(
      top: top + 8,
      left: 12,
      right: mapControlsReserve,
      child: RepaintBoundary(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.surface.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppTheme.borderOf(context).withValues(alpha: 0.55),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusChip(
                      icon: CupertinoIcons.circle_fill,
                      label: tripLabel,
                      color: tripColor,
                      active: meter.isRunning,
                    ),
                    StatusChip(
                      icon: CupertinoIcons.location_solid,
                      label: hasFix
                          ? (gpsLive ? 'GPS Live' : 'GPS Ready')
                          : 'No GPS',
                      color: hasFix ? primary : danger,
                      active: hasFix,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const _LiveClock(),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveClock extends StatefulWidget {
  const _LiveClock();

  @override
  State<_LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<_LiveClock> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppTheme.mutedOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          DateFormat('HH:mm').format(_now),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        Text(
          DateFormat('MMM d').format(_now),
          style: theme.textTheme.labelSmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}

// ── Draggable premium dashboard ─────────────────────────────────

class _DashboardSheet extends StatelessWidget {
  final ScrollController scrollController;
  final MeterProvider meter;
  final ThemeProvider themeProvider;
  final bool isNarrow;
  final bool isWide;
  final bool isCompact;
  final Future<void> Function([double size]) onExpand;
  final VoidCallback onOpenSettings;
  final VoidCallback onPrimaryAction;

  const _DashboardSheet({
    required this.scrollController,
    required this.meter,
    required this.themeProvider,
    required this.isNarrow,
    required this.isWide,
    required this.isCompact,
    required this.onExpand,
    required this.onOpenSettings,
    required this.onPrimaryAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(
            alpha: isDark ? 0.94 : 0.97,
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: AppTheme.borderOf(context).withValues(alpha: 0.75),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
              blurRadius: 24,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: ListView(
            controller: scrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              isWide ? 28 : 16,
              8,
              isWide ? 28 : 16,
              bottomPad + keyboard + 20,
            ),
            children: [
              Center(
                child: Semantics(
                  label: 'Drag dashboard',
                  child: Container(
                    width: 42,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.mutedOf(context).withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ),
              _HeaderRow(
                themeProvider: themeProvider,
                onSettings: onOpenSettings,
                onExpand: () => onExpand(0.60),
              ),
              const SizedBox(height: 12),
              _FareHeroCard(meter: meter, compact: isNarrow || isCompact),
              if (isCompact) ...[
                const SizedBox(height: 12),
                TripActionButton(
                  kind: _tripActionKind(meter),
                  compact: true,
                  onPressed: onPrimaryAction,
                ),
                const SizedBox(height: 10),
                _UnderAction(meter: meter),
                const SizedBox(height: 10),
                _CompactMetricsRow(meter: meter),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Pull up for full trip controls',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppTheme.mutedOf(context),
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 12),
                _TripStatusBanner(meter: meter),
                const SizedBox(height: 12),
                _MetricsGrid(meter: meter),
                const SizedBox(height: 16),
                TripActionButton(
                  kind: _tripActionKind(meter),
                  compact: isNarrow,
                  onPressed: onPrimaryAction,
                ),
                const SizedBox(height: 10),
                _UnderAction(meter: meter),
                const SizedBox(height: 12),
                PremiumSurfaceButton(
                  icon: CupertinoIcons.slider_horizontal_3,
                  title: 'Trip settings',
                  subtitle: 'Fuel efficiency, gas price, base fare',
                  onPressed: onOpenSettings,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Under the main button: who's riding, or, once a trip is stopped, what to do
/// with it.
class _UnderAction extends StatelessWidget {
  final MeterProvider meter;

  const _UnderAction({required this.meter});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryProvider>();
    final trip = history.trips.where((t) => t.id == meter.tripId).firstOrNull;
    if (!meter.canResumeTrip) return const _RiderPicker();
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: trip == null
                ? null
                : () => SplitScreen.open(context, trip),
            icon: const Icon(CupertinoIcons.person_2_fill, size: 18),
            label: const Text('Split fare'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: meter.resetTrip,
            icon: const Icon(CupertinoIcons.add, size: 18),
            label: const Text('New trip'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
            ),
          ),
        ),
      ],
    );
  }
}

/// Solo or barkada. With a group, the fare card shows each person's share live.
class _RiderPicker extends StatelessWidget {
  const _RiderPicker();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final barkada = context.watch<BarkadaProvider>();
    Widget label(String s, IconData icon, bool on) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16,
            color: on ? theme.colorScheme.primary : AppTheme.mutedOf(context),
          ),
          const SizedBox(width: 6),
          Text(
            s,
            style: theme.textTheme.titleSmall?.copyWith(
              color: on ? null : AppTheme.mutedOf(context),
            ),
          ),
        ],
      ),
    );

    return Row(
      children: [
        Expanded(
          child: CupertinoSlidingSegmentedControl<bool>(
            groupValue: barkada.riding,
            backgroundColor: theme.colorScheme.onSurface.withValues(
              alpha: 0.07,
            ),
            thumbColor: theme.colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.all(3),
            children: {
              false: label('Solo', CupertinoIcons.person_fill, !barkada.riding),
              true: label(
                'Barkada',
                CupertinoIcons.person_3_fill,
                barkada.riding,
              ),
            },
            onValueChanged: (v) => barkada.setRiding(v ?? false),
          ),
        ),
        AnimatedSize(
          duration: AppTheme.motion(context, const Duration(milliseconds: 220)),
          curve: Curves.easeOutCubic,
          child: barkada.riding
              ? Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: RiderStepper(
                    count: barkada.count,
                    onChanged: barkada.setCount,
                  ),
                )
              : const SizedBox(height: 44),
        ),
      ],
    );
  }
}

class _HeaderRow extends StatelessWidget {
  final ThemeProvider themeProvider;
  final VoidCallback onSettings;
  final VoidCallback onExpand;

  const _HeaderRow({
    required this.themeProvider,
    required this.onSettings,
    required this.onExpand,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppTheme.mutedOf(context);

    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: onExpand,
            behavior: HitTestBehavior.opaque,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BiyaheMeter',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                Text(
                  'Know your fare before you pay',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
        ),
        PremiumIconButton(
          tooltip: 'Trip settings',
          icon: CupertinoIcons.slider_horizontal_3,
          onPressed: onSettings,
        ),
        const SizedBox(width: 8),
        PremiumIconButton(
          tooltip: themeProvider.isDarkMode
              ? 'Switch to light mode'
              : 'Switch to dark mode',
          icon: themeProvider.isDarkMode
              ? CupertinoIcons.sun_max_fill
              : CupertinoIcons.moon_fill,
          accent: theme.colorScheme.primary,
          active: themeProvider.isDarkMode,
          onPressed: themeProvider.toggleTheme,
        ),
      ],
    );
  }
}

TripActionKind _tripActionKind(MeterProvider meter) {
  if (meter.isRunning) return TripActionKind.stop;
  if (meter.canResumeTrip) return TripActionKind.resume;
  return TripActionKind.start;
}

/// Taximeter-style readout: each digit rolls up on its own when it changes,
/// so only the centavos move until the pesos tick over.
@visibleForTesting
class RollingFare extends StatelessWidget {
  final String text;
  final TextStyle style;

  const RollingFare({super.key, required this.text, required this.style});

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 280);
    final chars = text.characters.toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < chars.length; i++)
          _digitSlot(chars[i], chars.length - i, duration),
      ],
    );
  }

  /// Keyed by position from the right so ₱9.99 → ₱10.00 keeps the decimals
  /// aligned and only adds a slot on the left.
  Widget _digitSlot(String c, int fromRight, Duration duration) {
    final glyph = Text(c, key: ValueKey(c), style: style);
    if (!RegExp(r'\d').hasMatch(c)) {
      return KeyedSubtree(key: ValueKey(fromRight), child: glyph);
    }
    return ClipRect(
      key: ValueKey(fromRight),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Widest digit fixes the slot width, so the row never jitters.
          Opacity(opacity: 0, child: Text('0', style: style)),
          AnimatedSwitcher(
            duration: duration,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) {
              final incoming = child.key == ValueKey(c);
              return SlideTransition(
                position: Tween<Offset>(
                  begin: Offset(0, incoming ? 1 : -1),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              );
            },
            child: glyph,
          ),
        ],
      ),
    );
  }
}

class _FareHeroCard extends StatelessWidget {
  final MeterProvider meter;
  final bool compact;

  const _FareHeroCard({required this.meter, required this.compact});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    String updateText;
    final lastUpdate = meter.lastUpdateTime;
    if (lastUpdate == null) {
      updateText = 'GPS not started';
    } else {
      final diff = DateTime.now().difference(lastUpdate);
      updateText = diff.inSeconds < 60
          ? 'Updated ${diff.inSeconds}s ago'
          : 'Updated ${diff.inMinutes}m ago';
    }

    final barkada = context.watch<BarkadaProvider>();

    return Semantics(
      label: 'Estimated fare ${meter.totalFare.toStringAsFixed(2)} pesos',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.fromLTRB(
          16,
          compact ? 12 : 16,
          16,
          compact ? 12 : 16,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF14171D), Color(0xFF1A1F28)]
                : const [Color(0xFF121417), Color(0xFF1C2430)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.16),
            width: 0.8,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CURRENT FARE',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white70,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: RollingFare(
                      text: '₱ ${meter.totalFare.toStringAsFixed(2)}',
                      style: AppTheme.fareStyle(
                        brightness: Brightness.dark,
                        fontSize: compact ? 30 : 40,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    barkada.riding
                        ? (meter.activePreset.perPassenger
                              ? '₱${(meter.totalFare * barkada.count).toStringAsFixed(2)} for all ${barkada.count}'
                              : '₱${(meter.totalFare / barkada.count).toStringAsFixed(2)} each for ${barkada.count}')
                        : updateText,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: barkada.riding
                          ? const Color(0xFF41D1FF)
                          : Colors.white60,
                      letterSpacing: 0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _FareDetail(
                    label: 'Base',
                    value: '₱${meter.baseFare.toStringAsFixed(0)}',
                  ),
                  const SizedBox(height: 8),
                  _FareDetail(
                    label: 'Rate',
                    value: '₱${meter.ratePerKm.toStringAsFixed(2)}/km',
                  ),
                  const SizedBox(height: 8),
                  _FareDetail(
                    label: 'Dist.',
                    value: '${meter.distanceKm.toStringAsFixed(2)} km',
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FareDetail extends StatelessWidget {
  final String label;
  final String value;

  const _FareDetail({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Colors.white38,
            letterSpacing: 0.5,
          ),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Colors.white70,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _TripStatusBanner extends StatelessWidget {
  final MeterProvider meter;

  const _TripStatusBanner({required this.meter});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final muted = AppTheme.mutedOf(context);

    late final String title;
    late final String subtitle;
    late final Color color;
    late final IconData icon;

    if (meter.isRunning) {
      title = 'Trip in progress';
      subtitle = 'Meter is tracking distance and waiting time';
      color = primary;
      icon = CupertinoIcons.checkmark_seal_fill;
    } else if (meter.canResumeTrip) {
      title = 'Trip paused';
      subtitle = 'Resume to continue from current totals';
      color = muted;
      icon = CupertinoIcons.pause_circle_fill;
    } else {
      title = 'Ready to start';
      subtitle = 'Map stays visible — pull up for full controls';
      color = muted;
      icon = CupertinoIcons.car_detailed;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactMetricsRow extends StatelessWidget {
  final MeterProvider meter;

  const _CompactMetricsRow({required this.meter});

  @override
  Widget build(BuildContext context) {
    final muted = AppTheme.mutedOf(context);
    final theme = Theme.of(context);

    Widget chip(String label, String value) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderOf(context)),
          ),
          child: Column(
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        chip('km', meter.distanceKm.toStringAsFixed(2)),
        const SizedBox(width: 8),
        chip('min waiting', meter.waitingMinutes.toStringAsFixed(1)),
        const SizedBox(width: 8),
        chip('km/h', meter.currentSpeed.toStringAsFixed(0)),
      ],
    );
  }
}

class _MetricsGrid extends StatelessWidget {
  final MeterProvider meter;

  const _MetricsGrid({required this.meter});

  @override
  Widget build(BuildContext context) {
    final fuelUsed = meter.kmPerLiter > 0
        ? meter.distanceKm / meter.kmPerLiter
        : 0.0;
    final primary = Theme.of(context).colorScheme.primary;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 520;
        final cards = [
          MetricCard(
            icon: CupertinoIcons.location_north_line_fill,
            label: 'Distance',
            value: meter.distanceKm.toStringAsFixed(2),
            unit: 'kilometers',
            accent: primary,
          ),
          MetricCard(
            icon: CupertinoIcons.clock_fill,
            label: 'Waiting',
            value: meter.waitingMinutes.toStringAsFixed(1),
            unit: 'minutes in traffic',
            accent: primary,
          ),
          MetricCard(
            icon: CupertinoIcons.speedometer,
            label: 'Speed',
            value: meter.currentSpeed.toStringAsFixed(0),
            unit: 'km/h',
            accent: primary,
          ),
          MetricCard(
            icon: FontAwesomeIcons.gasPump,
            label: 'Fuel',
            value: fuelUsed.toStringAsFixed(2),
            unit: 'liters est.',
            accent: primary,
          ),
        ];

        if (wide) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }

        return Column(
          children: [
            Row(
              children: [
                Expanded(child: cards[0]),
                const SizedBox(width: 10),
                Expanded(child: cards[1]),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: cards[2]),
                const SizedBox(width: 10),
                Expanded(child: cards[3]),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _SettingsBottomSheet extends StatelessWidget {
  final MeterProvider meter;
  final TextEditingController kmController;
  final TextEditingController gasController;
  final TextEditingController baseFareController;
  final FocusNode kmFocus;
  final FocusNode gasFocus;
  final FocusNode baseFareFocus;
  final bool editingKm;
  final bool editingGas;
  final bool editingBase;
  final VoidCallback onEditKm;
  final VoidCallback onEditGas;
  final VoidCallback onEditBase;
  final VoidCallback onSaveKm;
  final VoidCallback onSaveGas;
  final VoidCallback onSaveBase;

  const _SettingsBottomSheet({
    required this.meter,
    required this.kmController,
    required this.gasController,
    required this.baseFareController,
    required this.kmFocus,
    required this.gasFocus,
    required this.baseFareFocus,
    required this.editingKm,
    required this.editingGas,
    required this.editingBase,
    required this.onEditKm,
    required this.onEditGas,
    required this.onEditBase,
    required this.onSaveKm,
    required this.onSaveGas,
    required this.onSaveBase,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppTheme.mutedOf(context);
    final isNarrow = MediaQuery.sizeOf(context).width <= 393;
    final themeProvider = context.watch<ThemeProvider>();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.96),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: AppTheme.borderOf(context)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: muted.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Settings',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Fare, display, and safety',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close settings',
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.pop(context);
                  },
                  icon: const Icon(CupertinoIcons.xmark_circle_fill),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _SettingsGroup(
              title: 'Fare matrix',
              description: 'Pick your ride to use its fare',
              child: Consumer2<FareMatrixProvider, MeterProvider>(
                builder: (context, matrix, liveMeter, _) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InputDecorator(
                        decoration: const InputDecoration(
                          isDense: true,
                          border: OutlineInputBorder(),
                          labelText: 'Active preset',
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<FarePresetId>(
                            isExpanded: true,
                            value: matrix.presetId,
                            items: [
                              for (final preset in FarePreset.presets)
                                DropdownMenuItem(
                                  value: preset.id,
                                  child: Text(preset.name),
                                ),
                            ],
                            onChanged: (id) {
                              if (id == null) return;
                              matrix.selectPreset(id);
                              liveMeter.applyFareMatrix(matrix);
                              baseFareController.text = liveMeter.baseFare
                                  .toStringAsFixed(2);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        matrix.activePreset.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                      if (!matrix.activePreset.isFuelBased)
                        Text(
                          '₱${matrix.activePreset.flagdown.toStringAsFixed(0)} flagdown'
                          '${matrix.activePreset.includedKm > 0 ? ' (first ${matrix.activePreset.includedKm.toStringAsFixed(0)} km)' : ''} · '
                          '₱${matrix.activePreset.ratePerKm.toStringAsFixed(2)}/km · '
                          '₱${matrix.activePreset.waitingPerMinute.toStringAsFixed(2)}/min',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: muted,
                          ),
                        ),
                      // Store policy: government-sourced info needs its
                      // source and a non-affiliation notice.
                      const SizedBox(height: 6),
                      Text(
                        'Estimates based on LTFRB fare rates announced for '
                        '${FarePreset.ratesAsOf}. Biyahe Meter is not affiliated with or '
                        'endorsed by the LTFRB, and is not a substitute '
                        'for a sealed taximeter.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(48, 40),
                          ),
                          icon: const Icon(
                            CupertinoIcons.arrow_up_right_square,
                            size: 16,
                          ),
                          label: const Text(
                            'Check official rates (ltfrb.gov.ph)',
                          ),
                          onPressed: () => launchUrl(
                            Uri.parse('https://ltfrb.gov.ph'),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          CupertinoIcons.person_crop_circle_badge_checkmark,
                          color: theme.colorScheme.primary,
                        ),
                        title: Text(
                          matrix.discountLabel,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          matrix.discountEnabled
                              ? '20% discount applied to fare'
                              : 'No passenger discount',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                        value: matrix.discountEnabled,
                        onChanged: (v) {
                          matrix.setDiscountEnabled(v);
                          liveMeter.applyFareMatrix(matrix);
                        },
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            _SettingsGroup(
              title: 'Appearance',
              description: 'Light or dark',
              child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  themeProvider.isDarkMode
                      ? CupertinoIcons.moon_fill
                      : CupertinoIcons.sun_max_fill,
                  color: theme.colorScheme.primary,
                ),
                title: Text(
                  'Dark mode',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  themeProvider.isDarkMode
                      ? 'Dark dashboard active'
                      : 'Light dashboard active',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                value: themeProvider.isDarkMode,
                onChanged: (_) => themeProvider.toggleTheme(),
              ),
            ),
            const SizedBox(height: 14),
            _SettingsGroup(
              title: 'Fare inputs',
              description: 'Fuel efficiency, gas price, and base fare',
              child: Column(
                children: [
                  _SettingsTile(
                    icon: FontAwesomeIcons.gasPump,
                    label: 'Fuel efficiency',
                    hint: 'km per liter',
                    controller: kmController,
                    focusNode: kmFocus,
                    isEditing: editingKm,
                    compact: isNarrow,
                    onTapEdit: onEditKm,
                    onSave: onSaveKm,
                  ),
                  Divider(height: 1, color: AppTheme.borderOf(context)),
                  _SettingsTile(
                    icon: FontAwesomeIcons.pesoSign,
                    label: 'Gas price',
                    hint: 'pesos per liter',
                    controller: gasController,
                    focusNode: gasFocus,
                    isEditing: editingGas,
                    compact: isNarrow,
                    onTapEdit: onEditGas,
                    onSave: onSaveGas,
                  ),
                  Divider(height: 1, color: AppTheme.borderOf(context)),
                  _SettingsTile(
                    icon: FontAwesomeIcons.coins,
                    label: 'Base fare',
                    hint: 'starting amount',
                    controller: baseFareController,
                    focusNode: baseFareFocus,
                    isEditing: editingBase,
                    compact: isNarrow,
                    onTapEdit: onEditBase,
                    onSave: onSaveBase,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _SettingsGroup(
              title: 'Safety & history',
              description: 'Emergency call, trip sharing, past trips',
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      CupertinoIcons.phone_fill,
                      color: AppTheme.dangerOf(context),
                    ),
                    title: const Text('Call 911'),
                    subtitle: const Text(
                      'Philippine national emergency hotline',
                    ),
                    trailing: const Icon(CupertinoIcons.chevron_right),
                    onTap: () => launchUrl(Uri(scheme: 'tel', path: '911')),
                  ),
                  Divider(height: 1, color: AppTheme.borderOf(context)),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      CupertinoIcons.location_circle_fill,
                      color: theme.colorScheme.primary,
                    ),
                    title: const Text('Share my trip'),
                    subtitle: const Text(
                      'Send your location and fare to someone you trust. '
                      'Not an emergency service.',
                    ),
                    trailing: const Icon(CupertinoIcons.share),
                    onTap: () {
                      final live = context.read<MeterProvider>();
                      context.read<SosService>().shareLiveRoute(
                        position: live.currentPosition,
                        isRunning: live.isRunning,
                        totalFare: live.totalFare,
                        distanceKm: live.distanceKm,
                        presetName: live.activePreset.name,
                      );
                    },
                  ),
                  Divider(height: 1, color: AppTheme.borderOf(context)),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      CupertinoIcons.chart_bar_alt_fill,
                      color: theme.colorScheme.primary,
                    ),
                    title: const Text('Trip history'),
                    subtitle: const Text(
                      'Past trips, splits, totals, CSV export',
                    ),
                    trailing: const Icon(CupertinoIcons.chevron_right),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AnalyticsScreen(),
                        ),
                      );
                    },
                  ),
                  Divider(height: 1, color: AppTheme.borderOf(context)),
                  Consumer2<MeterProvider, MapCacheService>(
                    builder: (context, liveMeter, cache, _) {
                      return Column(
                        children: [
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            secondary: Icon(
                              CupertinoIcons.battery_25,
                              color: theme.colorScheme.primary,
                            ),
                            title: const Text('Battery saver GPS'),
                            subtitle: Text(
                              liveMeter.batterySaver
                                  ? 'Throttles updates when stationary'
                                  : 'Highest GPS update frequency',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                              ),
                            ),
                            value: liveMeter.batterySaver,
                            onChanged: liveMeter.setBatterySaver,
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            secondary: Icon(
                              CupertinoIcons.map,
                              color: theme.colorScheme.primary,
                            ),
                            title: const Text('Offline map cache'),
                            subtitle: Text(
                              cache.ready
                                  ? (cache.enabled
                                        ? 'Tiles cached for low-signal routes'
                                        : 'Using live network tiles only')
                                  : 'Cache unavailable on this platform',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                              ),
                            ),
                            value: cache.enabled && cache.ready,
                            onChanged: cache.ready ? cache.setEnabled : null,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              meter.activePreset.isFuelBased
                  ? 'Fuel mode · Current fare ₱${meter.totalFare.toStringAsFixed(2)}'
                  : '${meter.activePreset.name} · '
                        '₱${meter.activePreset.ratePerKm.toStringAsFixed(2)}/km · '
                        'Fare ₱${meter.totalFare.toStringAsFixed(2)}'
                        '${meter.discountEnabled ? ' · 20% off' : ''}',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  final String title;
  final String description;
  final Widget child;

  const _SettingsGroup({
    required this.title,
    required this.description,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppTheme.mutedOf(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderOf(context)),
        boxShadow: AppTheme.softShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            description,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final FaIconData icon;
  final String label;
  final String hint;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isEditing;
  final bool compact;
  final VoidCallback onTapEdit;
  final VoidCallback onSave;

  const _SettingsTile({
    required this.icon,
    required this.label,
    required this.hint,
    required this.controller,
    required this.focusNode,
    required this.isEditing,
    required this.compact,
    required this.onTapEdit,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppTheme.mutedOf(context);
    final success = AppTheme.successOf(context);
    final primary = theme.colorScheme.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isEditing ? null : onTapEdit,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 10 : 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(child: FaIcon(icon, size: 14, color: primary)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      hint,
                      style: theme.textTheme.labelSmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 88,
                child: isEditing
                    ? TextField(
                        controller: controller,
                        focusNode: focusNode,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textAlign: TextAlign.end,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                        ),
                        onSubmitted: (_) => onSave(),
                      )
                    : Text(
                        controller.text,
                        textAlign: TextAlign.end,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
              const SizedBox(width: 4),
              Pressable(
                onPressed: isEditing ? onSave : onTapEdit,
                semanticLabel: isEditing ? 'Save $label' : 'Edit $label',
                haptic: isEditing ? AppHaptic.medium : AppHaptic.selection,
                pressedScale: 0.92,
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isEditing
                        ? success.withValues(alpha: 0.14)
                        : primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isEditing
                        ? CupertinoIcons.checkmark_circle_fill
                        : CupertinoIcons.pencil,
                    size: 22,
                    color: isEditing ? success : muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
