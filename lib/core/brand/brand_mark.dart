import 'package:flutter/material.dart';
import 'package:biyahe_meter/core/brand/logo_paths.dart';

/// The Biyahe Meter logo, drawn in one ink so it sits on any paper.
class BrandMark extends StatelessWidget {
  final double height;
  final Color color;

  const BrandMark({super.key, required this.height, required this.color});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Biyahe Meter',
    image: true,
    child: CustomPaint(
      size: Size(height * LogoPaths.bounds.width / LogoPaths.bounds.height, height),
      painter: _MarkPainter(color),
    ),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.color);
  final Color color;

  static final Path _mark = () {
    final p = Path()
      ..addPath(LogoPaths.parse(LogoPaths.road), Offset.zero);
    for (final l in LogoPaths.letters) {
      p.addPath(LogoPaths.parse(l.d), Offset.zero);
    }
    for (final m in LogoPaths.meter) {
      p.addPath(LogoPaths.parse(m.d), Offset.zero);
    }
    for (final (x, y, w, h) in LogoPaths.dashes) {
      p.addRect(Rect.fromCenter(center: Offset(x, y), width: w, height: h));
    }
    return p;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.height / LogoPaths.bounds.height)
      ..translate(-LogoPaths.bounds.left, -LogoPaths.bounds.top)
      ..drawPath(_mark, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}
