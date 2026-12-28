import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/models/trip_record.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/theme/stock.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/features/history/history_provider.dart';
import 'package:biyahe_meter/features/split/barkada_provider.dart';
import 'package:biyahe_meter/features/split/fare_split.dart';
import 'package:biyahe_meter/services/receipt_service.dart';

/// Divides a finished trip's fare between friends.
class SplitScreen extends StatefulWidget {
  final TripRecord trip;

  const SplitScreen({super.key, required this.trip});

  static Future<void> open(BuildContext context, TripRecord trip) =>
      Navigator.of(context).push(
        CupertinoPageRoute<void>(builder: (_) => SplitScreen(trip: trip)),
      );

  @override
  State<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends State<SplitScreen> {
  late FareSplit _split;
  late final TextEditingController _extras;
  late final TextEditingController _payTo;

  TripRecord get _trip => widget.trip;
  SplitBill get _bill => _trip.bill;

  @override
  void initState() {
    super.initState();
    final barkada = context.read<BarkadaProvider>();
    // The trip passed in may be older than the split saved since.
    _split =
        context.read<HistoryProvider>().splitOf(_trip.id) ??
        _trip.split ??
        barkada.newSplit();
    _extras = TextEditingController(
      text: _split.extras > 0 ? _plain(_split.extras) : '',
    );
    _payTo = TextEditingController(text: barkada.payTo);
  }

  @override
  void dispose() {
    _extras.dispose();
    _payTo.dispose();
    super.dispose();
  }

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  /// Every change is saved with the trip, so nothing is lost on back.
  void _set(FareSplit next) {
    setState(() => _split = next);
    context.read<BarkadaProvider>().remember(next);
    context.read<HistoryProvider>().saveSplit(_trip, next);
  }

  void _setRider(int i, Rider r) =>
      _set(_split.copyWith(riders: [..._split.riders]..[i] = r));

  void _setCount(int n) {
    if (n < FareSplit.minRiders || n > FareSplit.maxRiders) return;
    final riders = [..._split.riders];
    while (riders.length < n) {
      riders.add(const Rider());
    }
    riders.length = n;
    _set(_split.copyWith(riders: riders, payer: math.min(_split.payer, n - 1)));
  }

  Future<void> _share({required bool copy}) async {
    final receipt = context.read<ReceiptService>();
    final messenger = ScaffoldMessenger.of(context);
    final text = receipt.splitText(
      _trip,
      _split,
      payTo: context.read<BarkadaProvider>().payTo,
    );
    if (copy) {
      await Clipboard.setData(ClipboardData(text: text));
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Copied. Paste it in the group chat.')),
        );
    } else {
      await receipt.shareText(text, subject: 'Our ride, split');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final result = _split.of(_bill);
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 640 ? (width - 600) / 2 : 20.0;
    final print = Print.of(context, FarePreset.stockOf(_trip.presetName));
    final pad = EdgeInsets.symmetric(horizontal: side);
    final hasSpare = _split.roundUp && result.over > 0.004;

    return Scaffold(
      appBar: AppBar(title: const Text('Split the fare')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                _Bill(
                  split: _split,
                  result: result,
                  colors: print,
                  side: side,
                  onCount: _setCount,
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: pad,
                  child: InkTabs<SplitMode>(
                    spread: true,
                    options: const {
                      SplitMode.equal: 'Equally',
                      SplitMode.byDropOff: 'By drop-off',
                      SplitMode.custom: 'Custom',
                    },
                    value: _split.mode,
                    onChanged: (m) => _set(_split.copyWith(mode: m)),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(side, 8, side, 4),
                  child: Text(switch (_split.mode) {
                    SplitMode.equal => 'Hati-hati. Everyone pays the same.',
                    SplitMode.byDropOff =>
                      'Got off early? You only share the road you rode.',
                    SplitMode.custom => 'Type what each person pays.',
                  }, style: text.bodySmall),
                ),
                for (var i = 0; i < _split.riders.length; i++)
                  Padding(
                    key: ValueKey(i),
                    padding: pad,
                    child: _RiderRow(
                      index: i,
                      split: _split,
                      amount: result.shares[i],
                      tripKm: _bill.distanceKm,
                      canDiscount: !_bill.alreadyDiscounted,
                      stock: FarePreset.stockOf(_trip.presetName),
                      onChanged: (r) => _setRider(i, r),
                      onPayer: () => _set(_split.copyWith(payer: i)),
                    ),
                  ),
                if (_split.mode == SplitMode.custom && !result.balanced)
                  Padding(
                    padding: EdgeInsets.fromLTRB(side, 14, side, 0),
                    child: Text(
                      '${money(-result.over)} still to cover.',
                      style: text.titleMedium?.copyWith(
                        color: AppTheme.dangerOf(context),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(side, 12, side, 0),
                  child: Text(
                    _bill.alreadyDiscounted
                        ? 'The 20% discount is already in this fare, so it is '
                              'not taken off again per person.'
                        : '20% off is for a senior, PWD or student. It comes '
                              'off their share of the fare only.',
                    style: text.bodySmall,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(side, 26, side, 4),
                  child: Text('Before you send it', style: text.titleLarge),
                ),
                Padding(
                  padding: pad,
                  child: _FieldRow(
                    label: 'Toll, parking, tip',
                    note: 'Shared equally',
                    field: _AmountField(
                      controller: _extras,
                      label: 'Toll, parking and tip in pesos',
                      onChanged: (v) => _set(_split.copyWith(extras: v ?? 0)),
                    ),
                  ),
                ),
                Padding(
                  padding: pad,
                  child: SwitchRow(
                    label: 'Round up to whole pesos',
                    note: hasSpare
                        ? '${money(result.over)} extra. Pang-tip na.'
                        : 'No hunting for centavos',
                    value: _split.roundUp,
                    onChanged: _split.mode == SplitMode.custom
                        ? null
                        : (v) => _set(_split.copyWith(roundUp: v)),
                  ),
                ),
                Padding(
                  padding: pad,
                  child: _FieldRow(
                    label: _split.riders[_split.payer].name.trim().isEmpty &&
                            _split.payer == 0
                        ? 'Pay me at'
                        : 'Pay ${_split.nameOf(_split.payer)} at',
                    note: 'GCash or Maya, added to the message',
                    field: _Box(
                      child: TextField(
                        controller: _payTo,
                        keyboardType: TextInputType.phone,
                        textAlign: TextAlign.center,
                        maxLength: 24,
                        style: text.titleSmall,
                        decoration: const InputDecoration(
                          hintText: '09XX XXX XXXX',
                          counterText: '',
                          isCollapsed: true,
                          border: InputBorder.none,
                        ),
                        onChanged: context.read<BarkadaProvider>().setPayTo,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(top: BorderSide(color: AppTheme.ruleOf(context))),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(side, 12, side, 12),
                child: Row(
                  children: [
                    LineButton(
                      label: 'Copy',
                      onPressed: () => _share(copy: true),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SolidButton(
                        label: 'Send to the group chat',
                        onPressed: () => _share(copy: false),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── The bill ────────────────────────────────────────────────────

class _Bill extends StatelessWidget {
  final FareSplit split;
  final SplitResult result;
  final Print colors;
  final double side;
  final ValueChanged<int> onCount;

  const _Bill({
    required this.split,
    required this.result,
    required this.colors,
    required this.side,
    required this.onCount,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final low = result.shares.reduce(math.min);
    final high = result.shares.reduce(math.max);
    // An odd centavo isn't worth showing as a range.
    final same = high - low < 0.015;

    return ColoredBox(
      color: colors.paper,
      child: Padding(
        padding: EdgeInsets.fromLTRB(side, 18, side, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 56,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      money(same ? high : low),
                      style: AppTheme.stencil(58, color: colors.ink),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      same ? 'each' : 'to ${money(high)} each',
                      style: text.titleLarge?.copyWith(color: colors.ink),
                    ),
                  ],
                ),
              ),
            ),
            Text(
              '${money(result.toPay)} to the driver',
              style: text.titleMedium?.copyWith(color: colors.ink),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 52,
              child: TornStrip(
                shares: result.shares,
                labels: [
                  for (var i = 0; i < split.riders.length; i++) _mark(split, i),
                ],
                ink: colors.ink,
                paper: colors.paper,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'How many of you?',
                    style: text.titleMedium?.copyWith(color: colors.ink),
                  ),
                ),
                CountStepper(
                  count: split.riders.length,
                  min: FareSplit.minRiders,
                  max: FareSplit.maxRiders,
                  noun: 'people',
                  onChanged: onCount,
                  ink: colors.ink,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A name's first letter, or the friend's number while it has no name.
String _mark(FareSplit split, int i) =>
    i > 0 && split.riders[i].name.trim().isEmpty
    ? '$i'
    : split.nameOf(i).characters.first.toUpperCase();

/// The bill as one strip, torn into a piece per person. Pieces are as wide as
/// what each one pays, and slide when that changes.
class TornStrip extends StatelessWidget {
  final List<double> shares;
  final List<String> labels;
  final Color ink, paper;

  const TornStrip({
    super.key,
    required this.shares,
    required this.labels,
    required this.ink,
    required this.paper,
  });

  @override
  Widget build(BuildContext context) {
    // Fixed length, so one more person grows a new piece out of nothing.
    final target = List.generate(
      FareSplit.maxRiders,
      (i) => i < shares.length ? shares[i] : 0.0,
    );
    return TweenAnimationBuilder<List<double>>(
      tween: _ListTween(end: target),
      duration: AppTheme.motion(context, const Duration(milliseconds: 380)),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) =>
          CustomPaint(painter: _StripPainter(v, labels, ink, paper)),
    );
  }
}

class _ListTween extends Tween<List<double>> {
  _ListTween({super.end});

  @override
  List<double> lerp(double t) => [
    for (var i = 0; i < end!.length; i++)
      begin![i] + (end![i] - begin![i]) * t,
  ];
}

class _StripPainter extends CustomPainter {
  _StripPainter(this.v, this.labels, this.ink, this.paper);

  final List<double> v;
  final List<String> labels;
  final Color ink, paper;

  static const _teeth = 7, _bite = 3.5, _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final total = v.fold(0.0, (a, b) => a + b);
    final fill = Paint()..color = ink;
    if (total <= 0) {
      canvas.drawRect(Offset.zero & size, fill..color = ink.withValues(alpha: .25));
      return;
    }
    final last = v.lastIndexWhere((s) => s > 0);
    var x = 0.0;
    for (var i = 0; i <= last; i++) {
      final w = v[i] / total * size.width;
      if (w > 0.5) {
        final left = x, right = x + w;
        final path = Path()..moveTo(left, 0);
        final step = size.height / (_teeth * 2);
        path.lineTo(right, 0);
        if (i < last) _tear(path, right - _gap, 0, step);
        path
          ..lineTo(right, size.height)
          ..lineTo(left, size.height);
        if (i > 0) _tear(path, left + _gap, size.height, -step);
        path.close();
        canvas.drawPath(path, fill);
        if (i < labels.length && w > 20) {
          final tp = TextPainter(
            text: TextSpan(
              text: labels[i],
              style: AppTheme.stencil(20, color: paper),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(
            canvas,
            Offset((left + right - tp.width) / 2, (size.height - tp.height) / 2),
          );
          tp.dispose();
        }
      }
      x += w;
    }
  }

  /// Zigzag down (or back up) a torn edge at [x].
  void _tear(Path path, double x, double from, double step) {
    for (var i = 0; i <= _teeth * 2; i++) {
      path.lineTo(x + (i.isEven ? -_bite / 2 : _bite / 2), from + step * i);
    }
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.v != v || old.ink != ink || old.labels != labels;
}

// ── People ──────────────────────────────────────────────────────

class _RiderRow extends StatefulWidget {
  final int index;
  final FareSplit split;
  final double amount;
  final double tripKm;
  final bool canDiscount;
  final Stock stock;
  final ValueChanged<Rider> onChanged;
  final VoidCallback onPayer;

  const _RiderRow({
    required this.index,
    required this.split,
    required this.amount,
    required this.tripKm,
    required this.canDiscount,
    required this.stock,
    required this.onChanged,
    required this.onPayer,
  });

  @override
  State<_RiderRow> createState() => _RiderRowState();
}

class _RiderRowState extends State<_RiderRow> {
  Rider get rider => widget.split.riders[widget.index];

  late final _name = TextEditingController(text: rider.name);
  late final _amount = TextEditingController(
    text: rider.customAmount == null
        ? ''
        : _SplitScreenState._plain(rider.customAmount!),
  );

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = AppTheme.mutedOf(context);
    final i = widget.index;
    final isPayer = widget.split.payer == i;
    final fallback = widget.split.nameOf(i);
    final settled = rider.settled && !isPayer;
    final dropOff = (rider.dropOffKm ?? widget.tripKm).clamp(
      0.0,
      widget.tripKm,
    );

    return Container(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.ruleOf(context))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                color: widget.stock.color,
                child: Text(
                  _mark(widget.split, i),
                  style: AppTheme.stencil(19, color: Print.bottle),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  maxLength: 24,
                  style: text.titleMedium,
                  decoration: InputDecoration(
                    hintText: i == 0 ? 'Me' : '$fallback, add a name',
                    hintStyle: text.titleMedium?.copyWith(color: muted),
                    counterText: '',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: InputBorder.none,
                  ),
                  onChanged: (v) => widget.onChanged(rider.copyWith(name: v)),
                ),
              ),
              const SizedBox(width: 8),
              if (widget.split.mode == SplitMode.custom)
                SizedBox(
                  width: 124,
                  child: _AmountField(
                    controller: _amount,
                    label: '$fallback pays, in pesos',
                    onChanged: (v) =>
                        widget.onChanged(rider.copyWith(customAmount: () => v)),
                  ),
                )
              else
                Text(
                  money(widget.amount),
                  style: AppTheme.stencil(
                    22,
                    color: settled ? muted : AppTheme.inkOf(context),
                  ).copyWith(
                    decoration: settled ? TextDecoration.lineThrough : null,
                    decorationColor: muted,
                  ),
                ),
            ],
          ),
          if (widget.split.mode == SplitMode.byDropOff && widget.tripKm > 0)
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: dropOff.toDouble(),
                    max: widget.tripKm,
                    semanticFormatterCallback: (v) =>
                        '$fallback got off at ${v.toStringAsFixed(1)} km',
                    onChanged: (v) => widget.onChanged(
                      rider.copyWith(
                        // Snap to "rode to the end" near the right edge.
                        dropOffKm: () => v >= widget.tripKm * 0.98 ? null : v,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: Text(
                    rider.dropOffKm == null
                        ? 'to the end'
                        : 'off at ${dropOff.toStringAsFixed(1)} km',
                    textAlign: TextAlign.end,
                    style: text.labelMedium?.copyWith(
                      fontFeatures: AppTheme.tabular,
                    ),
                  ),
                ),
              ],
            ),
          Wrap(
            spacing: 18,
            children: [
              _Tick(
                label: 'Paid driver',
                on: isPayer,
                onTap: isPayer ? null : widget.onPayer,
              ),
              if (!isPayer)
                _Tick(
                  label: 'Settled',
                  on: rider.settled,
                  onTap: () => widget.onChanged(
                    rider.copyWith(settled: !rider.settled),
                  ),
                ),
              if (widget.canDiscount)
                _Tick(
                  label: '20% off',
                  on: rider.discounted,
                  onTap: () => widget.onChanged(
                    rider.copyWith(discounted: !rider.discounted),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A box to tick on the form.
class _Tick extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;

  const _Tick({required this.label, required this.on, this.onTap});

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.inkOf(context);
    return Semantics(
      checked: on,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                tapFeedback();
                onTap!();
              },
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: on ? ink : null,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(
                    color: on ? ink : AppTheme.mutedOf(context),
                    width: 1.5,
                  ),
                ),
                child: on
                    ? Icon(
                        CupertinoIcons.checkmark_alt,
                        size: 15,
                        color: Theme.of(context).colorScheme.surface,
                      )
                    : null,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Fields ──────────────────────────────────────────────────────

class _FieldRow extends StatelessWidget {
  final String label;
  final String note;
  final Widget field;

  const _FieldRow({
    required this.label,
    required this.note,
    required this.field,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.ruleOf(context))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: text.titleMedium),
                Text(note, style: text.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(width: 148, child: field),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  final Widget child;
  const _Box({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      border: Border.all(
        color: AppTheme.inkOf(context).withValues(alpha: 0.45),
        width: 1.5,
      ),
      borderRadius: BorderRadius.circular(AppTheme.corner),
    ),
    child: child,
  );
}

class _AmountField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final ValueChanged<double?> onChanged;

  const _AmountField({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium;
    return Semantics(
      label: label,
      child: _Box(
        child: Row(
          children: [
            Text('₱', style: style?.copyWith(color: AppTheme.mutedOf(context))),
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                    RegExp(r'^\d{0,5}\.?\d{0,2}'),
                  ),
                ],
                textAlign: TextAlign.center,
                style: style,
                decoration: InputDecoration(
                  hintText: '0',
                  hintStyle: style?.copyWith(color: AppTheme.mutedOf(context)),
                  isCollapsed: true,
                  border: InputBorder.none,
                ),
                onChanged: (s) => onChanged(double.tryParse(s)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
