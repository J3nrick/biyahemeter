import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:biyahe_meter/core/brand/brand_mark.dart';
import 'package:biyahe_meter/core/brand/ride_icon.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/models/trip_record.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/widgets/navy_panel.dart';
import 'package:biyahe_meter/features/meter/widgets/rolling_fare.dart';

/// The finished trip on navy: the fare, the route's shape (no map, no
/// coordinates) and the logo. This is also the picture that gets shared, so it
/// looks the same day and night.
class TripCard extends StatelessWidget {
  final TripRecord trip;
  final List<LatLng> route;

  const TripCard({super.key, required this.trip, this.route = const []});

  @override
  Widget build(BuildContext context) {
    final preset = FarePreset.named(trip.presetName);
    final mins = trip.duration.inMinutes;
    const small = TextStyle(
      fontFamily: 'Inter',
      color: NavyPanel.soft,
      fontSize: 13,
      height: 1.4,
      fontWeight: FontWeight.w400,
      fontFeatures: AppTheme.tabular,
    );
    final facts = [
      (trip.distanceKm.toStringAsFixed(2), 'km'),
      mins > 0 ? ('$mins', 'min') : ('${trip.duration.inSeconds}', 'sec'),
      if (trip.waitingMinutes >= 1)
        ('${trip.waitingMinutes.floor()}', 'min waiting'),
    ];

    return MediaQuery.withNoTextScaling(
      child: NavyPanel(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (preset != null) ...[
                  RideIcon(preset.id, color: Colors.white, height: 26),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    FarePreset.signOf(trip.presetName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(DateFormat('MMM d, h:mm a').format(trip.endedAt), style: small),
              ],
            ),
            if (route.length >= 2)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: SizedBox(
                  height: 170,
                  child: CustomPaint(painter: RouteShapePainter(route)),
                ),
              )
            else
              const SizedBox(height: 26),
            SizedBox(
              height: 66,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: RollingFare(
                  text: money(trip.totalFare),
                  style: AppTheme.figure(66, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 18,
              children: [
                for (final (value, unit) in facts)
                  Text.rich(
                    TextSpan(
                      text: value,
                      style: small.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                      children: [
                        TextSpan(
                          text: ' $unit',
                          style: const TextStyle(
                            fontWeight: FontWeight.w400,
                            color: NavyPanel.soft,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(color: NavyPanel.rule),
            ),
            const Row(
              children: [
                BrandMark(height: 32, onNavy: true),
                SizedBox(width: 16),
                Expanded(
                  child: Text(
                    'Estimate, not a receipt',
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: small,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws the route fitted into the box with its real proportions.
@visibleForTesting
class RouteShapePainter extends CustomPainter {
  final List<LatLng> route;

  RouteShapePainter(this.route);

  /// Route points mapped into [size], keeping aspect ratio and centred.
  @visibleForTesting
  static List<Offset> fit(List<LatLng> route, Size size, {double pad = 10}) {
    // Longitude degrees shrink with latitude; scale so the shape isn't stretched.
    final k = math.cos(route.first.latitude * math.pi / 180);
    var minX = double.infinity, maxX = -double.infinity;
    var minY = double.infinity, maxY = -double.infinity;
    for (final p in route) {
      final x = p.longitude * k, y = -p.latitude;
      minX = math.min(minX, x);
      maxX = math.max(maxX, x);
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
    }
    final w = math.max(maxX - minX, 1e-9), h = math.max(maxY - minY, 1e-9);
    final s = math.min((size.width - 2 * pad) / w, (size.height - 2 * pad) / h);
    final ox = (size.width - w * s) / 2, oy = (size.height - h * s) / 2;
    return [
      for (final p in route)
        Offset(
          ox + (p.longitude * k - minX) * s,
          oy + (-p.latitude - minY) * s,
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pts = fit(route, size, pad: 16);
    final line = Path()..addPolygon(pts, false);
    final from = pts.first, to = pts.last;
    Paint stroke(double width, Color a, Color b) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = (to - from).distance < 1
          ? null
          : ui.Gradient.linear(from, to, [a, b])
      ..color = b;
    canvas
      // Light the road throws on the panel, then the road.
      ..drawPath(line, stroke(16, const Color(0x0A2FB6F8), const Color(0x2E41D1FF)))
      ..drawPath(line, stroke(5, const Color(0xFF3F78DB), AppTheme.cyan))
      // A ring where it began, a lit dot where it ended.
      ..drawCircle(from, 6.5, Paint()..color = const Color(0xFF0B1B3E))
      ..drawCircle(
        from,
        6.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF7FA9F0),
      )
      ..drawCircle(
        to,
        20,
        Paint()
          ..shader = ui.Gradient.radial(to, 20, const [
            Color(0x9941D1FF),
            Color(0x0041D1FF),
          ]),
      )
      ..drawCircle(to, 7, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(RouteShapePainter old) => old.route != route;
}
