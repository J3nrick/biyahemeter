import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';

/// The one rich surface in the app: the splash's navy, lit from below by the
/// road. Looks the same day and night, so its text is always white.
class NavyPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  const NavyPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = AppTheme.panel,
  });

  /// Second line of text on the panel; 8:1 against its lightest part.
  static const soft = Color(0xC7FFFFFF);
  static const rule = Color(0x24FFFFFF);

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _PanelPainter(radius),
      child: Padding(
        padding: padding,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: child,
        ),
      ),
    ),
  );
}

class _PanelPainter extends CustomPainter {
  const _PanelPainter(this.radius);
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(box, Radius.circular(radius));
    // An oval of light under the lower left corner.
    final squash = Float64List.fromList([
      size.width * 1.2, 0, 0, 0, //
      0, math.max(size.height * 1.45, 1), 0, 0, //
      0, 0, 1, 0, //
      size.width * 0.16, size.height * 1.12, 0, 1, //
    ]);
    canvas.drawRRect(
        shape,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            1,
            const [Color(0xFF163A7C), Color(0xFF0C1F48), Color(0xFF070F25)],
            const [0, 0.42, 1],
            TileMode.clamp,
            squash,
          ),
      );
    if (radius == 0) return;
    // A hair of light along the top edge.
    canvas.drawRRect(
      shape.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          const [Color(0x2EFFFFFF), Color(0x0DFFFFFF)],
        ),
    );
  }

  @override
  bool shouldRepaint(_PanelPainter old) => old.radius != radius;
}

/// The road from the logo, as the meter's own gauge: it is laid down as you
/// ride and starts over with every kilometre.
class RoadGauge extends StatelessWidget {
  final double km;

  /// A trip is running: the front of the road is lit.
  final bool live;

  const RoadGauge({super.key, required this.km, required this.live});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 14,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: km),
        duration: AppTheme.motion(context, const Duration(milliseconds: 700)),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => CustomPaint(painter: _RoadPainter(v, live)),
      ),
    ),
  );
}

class _RoadPainter extends CustomPainter {
  const _RoadPainter(this.km, this.live);
  final double km;
  final bool live;

  static const _dash = 5.0, _step = 11.0;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final x = 3 + (size.width - 6) * (km - km.floorToDouble());

    // What's left of this kilometre: lane dashes.
    final dash = Paint()..color = const Color(0x3DFFFFFF);
    for (var d = x + 12; d + _dash <= size.width; d += _step) {
      canvas.drawRRect(
        RRect.fromLTRBR(d, y - 1.5, d + _dash, y + 1.5, const Radius.circular(1.5)),
        dash,
      );
    }
    if (x > 4) {
      canvas.drawRRect(
        RRect.fromLTRBR(0, y - 2, x, y + 2, const Radius.circular(2)),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, y),
            Offset(x, y),
            const [Color(0x332FB6F8), AppTheme.cyan],
          ),
      );
    }
    if (live) {
      canvas.drawCircle(
        Offset(x, y),
        15,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(x, y),
            15,
            const [Color(0xB341D1FF), Color(0x0041D1FF)],
          ),
      );
    }
    canvas.drawCircle(
      Offset(x, y),
      4.5,
      Paint()..color = live ? Colors.white : const Color(0xB3FFFFFF),
    );
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.km != km || old.live != live;
}
