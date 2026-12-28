import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:biyahe_meter/core/models/trip_record.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/features/history/history_provider.dart';
import 'package:biyahe_meter/features/meter/widgets/premium_buttons.dart';
import 'package:biyahe_meter/features/split/barkada_provider.dart';
import 'package:biyahe_meter/features/split/fare_split.dart';
import 'package:biyahe_meter/services/receipt_service.dart';

/// One colour per rider, in the ring, the avatars and the share card.
const riderColors = <Color>[
  Color(0xFF41D1FF),
  Color(0xFFFFB800),
  Color(0xFFFF7A66),
  Color(0xFF3FD6A0),
  Color(0xFFA78BFA),
  Color(0xFFF472B6),
  Color(0xFF6C93FF),
  Color(0xFFB5D334),
  Color(0xFFFB923C),
  Color(0xFF2DD4BF),
  Color(0xFFE879F9),
  Color(0xFF94A3B8),
];

/// Divides a finished trip's fare between friends.
class SplitScreen extends StatefulWidget {
  final TripRecord trip;

  const SplitScreen({super.key, required this.trip});

  static Future<void> open(BuildContext context, TripRecord trip) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SplitScreen(trip: trip)),
      );

  @override
  State<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends State<SplitScreen> {
  late FareSplit _split;
  late final TextEditingController _extras;
  late final TextEditingController _payTo;
  final _money = NumberFormat.currency(locale: 'en_PH', symbol: '₱');

  TripRecord get _trip => widget.trip;
  SplitBill get _bill => _trip.bill;

  @override
  void initState() {
    super.initState();
    final barkada = context.read<BarkadaProvider>();
    _split = _trip.split ?? barkada.newSplit();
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
    HapticFeedback.selectionClick().ignore();
    final riders = [..._split.riders];
    while (riders.length < n) {
      riders.add(const Rider());
    }
    riders.length = n;
    _set(
      _split.copyWith(riders: riders, payer: math.min(_split.payer, n - 1)),
    );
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
    final theme = Theme.of(context);
    final result = _split.of(_bill);
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 640 ? (width - 600) / 2 : 16.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Split the fare')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(side, 4, side, 24),
              children: [
                _HeroCard(
                  split: _split,
                  result: result,
                  money: _money,
                  onCount: _setCount,
                ),
                const SizedBox(height: 14),
                _ModePicker(
                  mode: _split.mode,
                  onChanged: (m) => _set(_split.copyWith(mode: m)),
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < _split.riders.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _RiderCard(
                      key: ValueKey(i),
                      index: i,
                      split: _split,
                      amount: result.shares[i],
                      tripKm: _bill.distanceKm,
                      canDiscount: !_bill.alreadyDiscounted,
                      money: _money,
                      onChanged: (r) => _setRider(i, r),
                      onPayer: () => _set(_split.copyWith(payer: i)),
                    ),
                  ),
                if (!_bill.alreadyDiscounted)
                  const _Note(
                    '20% off is for a senior, PWD or student. It comes off '
                    'their share of the fare only.',
                  ),
                if (_bill.alreadyDiscounted)
                  _Note(
                    'The 20% discount is already in this fare, so it is not '
                    'taken off again per person.',
                  ),
                if (_split.mode == SplitMode.custom && !result.balanced)
                  _Note(
                    '${_money.format(-result.over)} still to cover.',
                    danger: true,
                  ),
                const SizedBox(height: 6),
                _Panel(
                  child: Column(
                    children: [
                      _FieldRow(
                        icon: CupertinoIcons.ticket,
                        label: 'Toll, parking, tip',
                        hint: 'Shared equally',
                        field: _AmountField(
                          controller: _extras,
                          label: 'Toll, parking and tip in pesos',
                          onChanged: (v) =>
                              _set(_split.copyWith(extras: v ?? 0)),
                        ),
                      ),
                      const _Hairline(),
                      SwitchListTile.adaptive(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                        ),
                        title: Text(
                          'Round up to whole pesos',
                          style: theme.textTheme.titleSmall,
                        ),
                        subtitle: Text(
                          _split.roundUp && result.over > 0.004
                              ? '${_money.format(result.over)} extra. Panalo, may pang-tip.'
                              : 'No more hunting for centavos',
                          style: theme.textTheme.bodySmall,
                        ),
                        value: _split.roundUp,
                        onChanged: _split.mode == SplitMode.custom
                            ? null
                            : (v) => _set(_split.copyWith(roundUp: v)),
                      ),
                      const _Hairline(),
                      _FieldRow(
                        icon: CupertinoIcons.device_phone_portrait,
                        label: 'Pay ${_split.nameOf(_split.payer)} at',
                        hint: 'GCash or Maya, added to the message',
                        field: TextField(
                          controller: _payTo,
                          keyboardType: TextInputType.phone,
                          textAlign: TextAlign.end,
                          maxLength: 24,
                          style: theme.textTheme.titleSmall,
                          decoration: const InputDecoration(
                            hintText: '09XX XXX XXXX',
                            counterText: '',
                            isDense: true,
                            border: InputBorder.none,
                          ),
                          onChanged: context.read<BarkadaProvider>().setPayTo,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _ShareBar(
            side: side,
            onShare: () => _share(copy: false),
            onCopy: () => _share(copy: true),
          ),
        ],
      ),
    );
  }
}

// ── The bill ────────────────────────────────────────────────────

class _HeroCard extends StatelessWidget {
  final FareSplit split;
  final SplitResult result;
  final NumberFormat money;
  final ValueChanged<int> onCount;

  const _HeroCard({
    required this.split,
    required this.result,
    required this.money,
    required this.onCount,
  });

  @override
  Widget build(BuildContext context) {
    final low = result.shares.reduce(math.min);
    final high = result.shares.reduce(math.max);
    // An odd centavo isn't worth showing as a range.
    final same = high - low < 0.015;
    final n = split.riders.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const RadialGradient(
          center: Alignment(-0.5, -0.4),
          radius: 1.5,
          colors: [Color(0xFF0F2452), Color(0xFF060D20), Color(0xFF020409)],
          stops: [0.0, 0.65, 1.0],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 128,
                child: SplitRing(
                  shares: result.shares,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '÷ $n',
                        style: AppTheme.fareStyle(
                          brightness: Brightness.dark,
                          fontSize: 24,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'riders',
                        style: TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      same ? 'Each pays' : 'Each pays from',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        money.format(same ? high : low),
                        style: AppTheme.fareStyle(
                          brightness: Brightness.dark,
                          fontSize: 32,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (!same) ...[
                      const SizedBox(height: 4),
                      Text(
                        'up to ${money.format(high)}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      '${money.format(result.toPay)} to the driver',
                      style: const TextStyle(
                        color: Color(0xFF41D1FF),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          RiderStepper(count: n, onChanged: onCount, onDark: true),
        ],
      ),
    );
  }
}

/// Everyone's share as a slice of the ring; slices glide when shares change.
class SplitRing extends StatelessWidget {
  final List<double> shares;
  final Widget child;

  const SplitRing({super.key, required this.shares, required this.child});

  @override
  Widget build(BuildContext context) {
    // Fixed length, so adding a rider grows a new slice out of nothing.
    final target = List.generate(
      FareSplit.maxRiders,
      (i) => i < shares.length ? shares[i] : 0.0,
    );
    return TweenAnimationBuilder<List<double>>(
      tween: _ListTween(end: target),
      duration: AppTheme.motion(context, const Duration(milliseconds: 420)),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => CustomPaint(
        painter: _RingPainter(v),
        child: Center(child: child),
      ),
      child: child,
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

class _RingPainter extends CustomPainter {
  final List<double> v;
  _RingPainter(this.v);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 13.0;
    final rect = (Offset.zero & size).deflate(stroke / 2 + 1);
    final total = v.fold(0.0, (a, b) => a + b);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    if (total <= 0) {
      canvas.drawOval(rect, p..color = Colors.white12);
      return;
    }
    const gap = 0.07;
    var a = -math.pi / 2;
    for (var i = 0; i < v.length; i++) {
      final sweep = v[i] / total * math.pi * 2;
      if (sweep > gap) {
        canvas.drawArc(
          rect,
          a + gap / 2,
          sweep - gap,
          false,
          p..color = riderColors[i % riderColors.length],
        );
      }
      a += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v;
}

/// − 4 riders +
class RiderStepper extends StatelessWidget {
  final int count;
  final ValueChanged<int> onChanged;
  final bool onDark;

  const RiderStepper({
    super.key,
    required this.count,
    required this.onChanged,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = onDark ? Colors.white : Theme.of(context).colorScheme.onSurface;
    Widget button(IconData icon, String label, int next) {
      final on = next >= FareSplit.minRiders && next <= FareSplit.maxRiders;
      return IconButton(
        tooltip: label,
        onPressed: on ? () => onChanged(next) : null,
        style: IconButton.styleFrom(
          foregroundColor: fg,
          disabledForegroundColor: fg.withValues(alpha: 0.3),
          backgroundColor: fg.withValues(alpha: 0.10),
          disabledBackgroundColor: fg.withValues(alpha: 0.04),
          fixedSize: const Size(44, 44),
        ),
        icon: Icon(icon, size: 18),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(CupertinoIcons.minus, 'One rider fewer', count - 1),
        SizedBox(
          width: onDark ? 96 : 36,
          child: Text(
            onDark ? '$count people' : '$count',
            textAlign: TextAlign.center,
            semanticsLabel: '$count people',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: fg,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        button(CupertinoIcons.plus, 'One more rider', count + 1),
      ],
    );
  }
}

// ── How to split ────────────────────────────────────────────────

class _ModePicker extends StatelessWidget {
  final SplitMode mode;
  final ValueChanged<SplitMode> onChanged;

  const _ModePicker({required this.mode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget label(String s, SplitMode m) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Text(
        s,
        style: theme.textTheme.titleSmall?.copyWith(
          color: m == mode
              ? theme.colorScheme.onSurface
              : AppTheme.mutedOf(context),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CupertinoSlidingSegmentedControl<SplitMode>(
          groupValue: mode,
          backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.07),
          thumbColor: theme.brightness == Brightness.dark
              ? theme.colorScheme.surfaceContainerHighest
              : theme.colorScheme.surface,
          padding: const EdgeInsets.all(3),
          children: {
            SplitMode.equal: label('Equal', SplitMode.equal),
            SplitMode.byDropOff: label('By drop-off', SplitMode.byDropOff),
            SplitMode.custom: label('Custom', SplitMode.custom),
          },
          onValueChanged: (m) {
            if (m != null) onChanged(m);
          },
        ),
        const SizedBox(height: 8),
        Text(
          switch (mode) {
            SplitMode.equal => 'Hati-hati. Everyone pays the same.',
            SplitMode.byDropOff =>
              'Got off early? You only share the road you rode.',
            SplitMode.custom => 'Type what each person pays.',
          },
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

// ── People ──────────────────────────────────────────────────────

class _RiderCard extends StatefulWidget {
  final int index;
  final FareSplit split;
  final double amount;
  final double tripKm;
  final bool canDiscount;
  final NumberFormat money;
  final ValueChanged<Rider> onChanged;
  final VoidCallback onPayer;

  const _RiderCard({
    super.key,
    required this.index,
    required this.split,
    required this.amount,
    required this.tripKm,
    required this.canDiscount,
    required this.money,
    required this.onChanged,
    required this.onPayer,
  });

  @override
  State<_RiderCard> createState() => _RiderCardState();
}

class _RiderCardState extends State<_RiderCard> {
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
    final theme = Theme.of(context);
    final muted = AppTheme.mutedOf(context);
    final i = widget.index;
    final isPayer = widget.split.payer == i;
    final color = riderColors[i % riderColors.length];
    final fallback = widget.split.nameOf(i);
    final initial = fallback.characters.first.toUpperCase();
    final numbered = i > 0 && rider.name.trim().isEmpty;
    final settled = rider.settled && !isPayer;
    final dropOff = (rider.dropOffKm ?? widget.tripKm).clamp(
      0.0,
      widget.tripKm,
    );

    return _Panel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    numbered ? '$i' : initial,
                    style: const TextStyle(
                      color: Color(0xFF060D20),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    maxLength: 24,
                    style: theme.textTheme.titleMedium,
                    decoration: InputDecoration(
                      hintText: fallback,
                      hintStyle: theme.textTheme.titleMedium?.copyWith(
                        color: muted,
                      ),
                      counterText: '',
                      isDense: true,
                      border: InputBorder.none,
                    ),
                    onChanged: (v) => widget.onChanged(rider.copyWith(name: v)),
                  ),
                ),
                const SizedBox(width: 8),
                if (widget.split.mode == SplitMode.custom)
                  SizedBox(
                    width: 104,
                    child: _AmountField(
                      controller: _amount,
                      label: '$fallback pays, in pesos',
                      onChanged: (v) => widget.onChanged(
                        rider.copyWith(customAmount: () => v),
                      ),
                    ),
                  )
                else
                  Text(
                    widget.money.format(widget.amount),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: settled ? muted : null,
                      decoration: settled ? TextDecoration.lineThrough : null,
                      fontFeatures: const [FontFeature.tabularFigures()],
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
                      activeColor: color,
                      semanticFormatterCallback: (v) =>
                          '$fallback got off at ${v.toStringAsFixed(1)} km',
                      onChanged: (v) => widget.onChanged(
                        rider.copyWith(
                          // Snap to "rode to the end" near the right edge.
                          dropOffKm: () =>
                              v >= widget.tripKm * 0.98 ? null : v,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 84,
                    child: Text(
                      rider.dropOffKm == null
                          ? 'to the end'
                          : 'off at ${dropOff.toStringAsFixed(1)} km',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 4),
            Container(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.only(left: 50),
              child: Wrap(
                spacing: 8,
                children: [
                  _Tag(
                    label: 'Paid driver',
                    on: isPayer,
                    onTap: isPayer ? null : widget.onPayer,
                  ),
                  if (!isPayer)
                    _Tag(
                      label: 'Settled',
                      on: rider.settled,
                      onTap: () => widget.onChanged(
                        rider.copyWith(settled: !rider.settled),
                      ),
                    ),
                  if (widget.canDiscount)
                    _Tag(
                      label: '20% off',
                      on: rider.discounted,
                      onTap: () => widget.onChanged(
                        rider.copyWith(discounted: !rider.discounted),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A quiet toggle: outlined when off, filled with a check when on.
class _Tag extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;

  const _Tag({required this.label, required this.on, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick().ignore();
                onTap!();
              },
        borderRadius: BorderRadius.circular(99),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: on ? primary.withValues(alpha: 0.13) : null,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(
                color: on
                    ? primary.withValues(alpha: 0.5)
                    : AppTheme.borderOf(context),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (on) ...[
                  Icon(CupertinoIcons.checkmark_alt, size: 13, color: primary),
                  const SizedBox(width: 4),
                ],
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: on ? primary : null,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Small parts ─────────────────────────────────────────────────

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: AppTheme.borderOf(context), width: 0.8),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    indent: 14,
    endIndent: 14,
    color: AppTheme.borderOf(context),
  );
}

class _FieldRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;
  final Widget field;

  const _FieldRow({
    required this.icon,
    required this.label,
    required this.hint,
    required this.field,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.mutedOf(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(hint, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(width: 124, child: field),
        ],
      ),
    );
  }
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
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d{0,5}\.?\d{0,2}')),
        ],
        textAlign: TextAlign.end,
        style: style,
        decoration: InputDecoration(
          prefixText: '₱ ',
          prefixStyle: style?.copyWith(color: AppTheme.mutedOf(context)),
          hintText: '0',
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppTheme.borderOf(context)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Theme.of(context).colorScheme.primary,
              width: 1.5,
            ),
          ),
        ),
        onChanged: (s) => onChanged(double.tryParse(s)),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  final bool danger;
  const _Note(this.text, {this.danger = false});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: danger ? AppTheme.dangerOf(context) : null,
        fontWeight: danger ? FontWeight.w700 : null,
      ),
    ),
  );
}

class _ShareBar extends StatelessWidget {
  final double side;
  final VoidCallback onShare;
  final VoidCallback onCopy;

  const _ShareBar({
    required this.side,
    required this.onShare,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: AppTheme.borderOf(context))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(side, 12, side, 12),
          child: Row(
            children: [
              Expanded(
                child: PremiumConfirmButton(
                  label: 'Send to the group chat',
                  enabled: true,
                  icon: CupertinoIcons.paperplane_fill,
                  onPressed: onShare,
                ),
              ),
              const SizedBox(width: 10),
              PremiumIconButton(
                tooltip: 'Copy the split',
                icon: CupertinoIcons.doc_on_doc,
                onPressed: onCopy,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
