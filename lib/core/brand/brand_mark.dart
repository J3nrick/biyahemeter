import 'package:flutter/material.dart';
import 'package:biyahe_meter/core/brand/logo_paths.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';

/// The Biyahe Meter logo in its own colours, for navy or for white.
class BrandMark extends StatelessWidget {
  final double height;
  final bool onNavy;

  const BrandMark({super.key, required this.height, required this.onNavy});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Biyahe Meter',
    image: true,
    child: CustomPaint(
      size: Size(height * LogoPaths.bounds.width / LogoPaths.bounds.height, height),
      painter: _MarkPainter(onNavy),
    ),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.onNavy);
  final bool onNavy;

  static final Path _road = () {
    final p = LogoPaths.parse(LogoPaths.road);
    for (final (x, y, w, h) in LogoPaths.dashes) {
      p.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, y), width: w, height: h),
          Radius.circular((w < h ? w : h) * 0.22),
        ),
      );
    }
    return p;
  }();

  static Path _join(Iterable<String> parts) {
    final p = Path();
    for (final d in parts) {
      p.addPath(LogoPaths.parse(d), Offset.zero);
    }
    return p;
  }

  static final Path _name = _join(LogoPaths.letters.map((l) => l.d));
  static final Path _meter = _join(LogoPaths.meter.map((m) => m.d));

  @override
  void paint(Canvas canvas, Size size) {
    final (name, road, meter) = onNavy
        ? (Colors.white, AppTheme.road, AppTheme.cyan)
        : (
            const Color(0xFF0B0F18),
            const Color(0xFF2F7DD8),
            const Color(0xFF1F55B0),
          );
    canvas
      ..scale(size.height / LogoPaths.bounds.height)
      ..translate(-LogoPaths.bounds.left, -LogoPaths.bounds.top)
      ..drawPath(_name, Paint()..color = name)
      ..drawPath(_road, Paint()..color = road)
      ..drawPath(_meter, Paint()..color = meter);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.onNavy != onNavy;
}
