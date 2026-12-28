import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:biyahe_meter/core/theme/stock.dart';

/// Where the ten kilometre marks sit along the top of a ticket.
class PunchLayout {
  PunchLayout(this.width, {this.side = 20, this.top = 14});

  final double width, side, top;

  static const marks = 10;

  /// Height the row takes, marks and margins included.
  static const height = 56.0;

  late final double radius = math.min(14.5, (width - 2 * side) / marks * 0.42);

  Offset centre(int i) {
    final first = side + radius, last = width - side - radius;
    return Offset(first + (last - first) * i / (marks - 1), top + radius);
  }

  /// Which ten are showing: 0 is 1–10, 1 is 11–20. The tenth punch stays in
  /// view until the eleventh kilometre is done.
  static int pageOf(double km) {
    final done = km.floor();
    return done == 0 ? 0 : (done - 1) ~/ marks;
  }
}

/// A conductor's ticket. Every kilometre travelled punches a hole along the
/// top edge, right through to whatever is behind it (the map).
///
/// Put [PunchLayout.height] of clear space at the top of [child].
class PunchedTicket extends StatefulWidget {
  final double km;

  /// Kilometres the starting fare already pays for; bracketed under the row.
  final double includedKm;
  final Print colors;
  final double elevation;

  /// Height of the tear-off stub at the bottom; notches mark the tear line.
  final double? stub;
  final Widget child;

  const PunchedTicket({
    super.key,
    required this.km,
    required this.colors,
    required this.child,
    this.includedKm = 0,
    this.elevation = 0,
    this.stub,
  });

  @override
  State<PunchedTicket> createState() => _PunchedTicketState();
}

class _PunchedTicketState extends State<PunchedTicket>
    with SingleTickerProviderStateMixin {
  late final _punch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );

  @override
  void didUpdateWidget(PunchedTicket old) {
    super.didUpdateWidget(old);
    if (widget.km.floor() > old.km.floor()) {
      HapticFeedback.mediumImpact().ignore();
      if (!MediaQuery.disableAnimationsOf(context)) _punch.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _punch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PhysicalShape(
      clipper: _Holes(widget.km, _punch, widget.stub),
      clipBehavior: Clip.antiAlias,
      color: widget.colors.paper,
      elevation: widget.elevation,
      shadowColor: Colors.black.withValues(alpha: 0.55),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          if (widget.stub case final stub?)
            Positioned(
              left: 14,
              right: 14,
              bottom: stub - 0.75,
              height: 1.5,
              child: CustomPaint(painter: _TearLine(widget.colors.ink)),
            ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: PunchLayout.height,
            child: IgnorePointer(
              child: Semantics(
                label: '${widget.km.toStringAsFixed(1)} kilometers travelled',
                child: CustomPaint(
                  painter: PunchPainter(
                    km: widget.km,
                    includedKm: widget.includedKm,
                    ink: widget.colors.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Holes extends CustomClipper<Path> {
  _Holes(this.km, this.punch, this.stub) : super(reclip: punch);

  final double km;
  final double? stub;
  final Animation<double> punch;

  @override
  Path getClip(Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    final layout = PunchLayout(size.width);
    final done = km.floor() - PunchLayout.pageOf(km) * PunchLayout.marks;
    for (var i = 0; i < done; i++) {
      final t = i == done - 1 ? Curves.easeOutBack.transform(punch.value) : 1.0;
      if (t <= 0) continue;
      path.addOval(
        Rect.fromCircle(center: layout.centre(i), radius: layout.radius * t),
      );
    }
    if (stub == null) return path;
    final y = size.height - stub!;
    final notches = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, y), radius: 9))
      ..addOval(Rect.fromCircle(center: Offset(size.width, y), radius: 9));
    return Path.combine(PathOperation.difference, path, notches);
  }

  @override
  bool shouldReclip(_Holes old) =>
      old.km.floor() != km.floor() || old.stub != stub;
}

class _TearLine extends CustomPainter {
  _TearLine(this.ink);
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = ink.withValues(alpha: 0.6);
    final n = (size.width / 9).floor();
    final step = size.width / n;
    for (var i = 0; i < n; i++) {
      canvas.drawRect(Rect.fromLTWH(i * step + step * .2, 0, step * .6, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_TearLine old) => old.ink != ink;
}

/// The printed part: numbered rings, and the one being filled right now.
class PunchPainter extends CustomPainter {
  PunchPainter({
    required this.km,
    required this.ink,
    this.includedKm = 0,
  });

  final double km, includedKm;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = PunchLayout(size.width);
    final page = PunchLayout.pageOf(km);
    final first = page * PunchLayout.marks;
    final done = km.floor() - first;
    final r = layout.radius;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (var i = 0; i < PunchLayout.marks; i++) {
      final c = layout.centre(i);
      if (i < done) continue;
      canvas.drawCircle(c, r - 0.75, line..color = ink.withValues(alpha: 0.5));
      if (i == done && km > first + done) {
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r - 1.5),
          -math.pi / 2,
          (km - km.floor()) * math.pi * 2,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = ink,
        );
      }
      final tp = TextPainter(
        text: TextSpan(
          text: '${first + i + 1}',
          style: TextStyle(
            fontFamily: 'Saira',
            fontWeight: FontWeight.w600,
            fontSize: first + i + 1 >= 100 ? 11 : 13,
            height: 1,
            leadingDistribution: TextLeadingDistribution.even,
            color: ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }

    // A line under the kilometres the starting fare already covers.
    final covered = (includedKm - first).clamp(0, PunchLayout.marks).floor();
    if (covered > 0) {
      final y = layout.centre(0).dy + r + 5;
      canvas.drawLine(
        Offset(layout.centre(0).dx - r, y),
        Offset(layout.centre(covered - 1).dx + r, y),
        Paint()
          ..strokeWidth = 3
          ..color = ink,
      );
    }
  }

  @override
  bool shouldRepaint(PunchPainter old) =>
      old.km != km || old.ink != ink || old.includedKm != includedKm;
}
