import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:biyahe_meter/core/brand/brand_mark.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/models/trip_record.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/theme/stock.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/widgets/punched_ticket.dart';
import 'package:biyahe_meter/features/meter/widgets/rolling_fare.dart';

/// The finished trip as a printed ticket: punched for every kilometre, with
/// the route's shape (no map, no coordinates) and a tear-off stub. This is also
/// the picture that gets shared, so it looks the same day and night.
class TripCard extends StatelessWidget {
  final TripRecord trip;
  final List<LatLng> route;

  const TripCard({super.key, required this.trip, this.route = const []});

  static const _stub = 76.0;

  @override
  Widget build(BuildContext context) {
    final stock = FarePreset.stockOf(trip.presetName);
    const ink = Print.bottle;
    final mins = trip.duration.inMinutes;
    const small = TextStyle(
      color: ink,
      fontFamily: 'Saira',
      fontSize: 14,
      height: 1.3,
      fontWeight: FontWeight.w500,
      fontFeatures: AppTheme.tabular,
    );
    final facts = [
      '${trip.distanceKm.toStringAsFixed(2)} km',
      mins > 0 ? '$mins min' : '${trip.duration.inSeconds} s',
      if (trip.waitingMinutes >= 1)
        '${trip.waitingMinutes.toStringAsFixed(0)} min waiting',
    ];

    return MediaQuery.withNoTextScaling(
      child: PunchedTicket(
        km: trip.distanceKm,
        colors: Print(stock.color, ink),
        stub: _stub,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: PunchLayout.height),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    FarePreset.signOf(trip.presetName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.stencil(22, color: ink),
                  ),
                  if (route.length >= 2)
                    SizedBox(
                      height: 140,
                      child: CustomPaint(
                        painter: RouteShapePainter(
                          route,
                          ink: ink,
                          paper: stock.color,
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 18),
                  SizedBox(
                    height: 74,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: RollingFare(
                        text: money(trip.totalFare),
                        style: AppTheme.stencil(78, color: ink),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 20,
                    children: [
                      for (final f in facts)
                        Text(
                          f,
                          style: small.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
            SizedBox(
              height: _stub,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const BrandMark(height: 34, color: ink),
                    const SizedBox(width: 16),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              DateFormat('MMM d, h:mm a').format(trip.endedAt),
                              style: small,
                            ),
                            const Text('Estimate, not a receipt', style: small),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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
  final Color ink, paper;

  RouteShapePainter(this.route, {required this.ink, required this.paper});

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
    final pts = fit(route, size, pad: 14);
    canvas
      ..drawPath(
        Path()..addPolygon(pts, false),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = ink,
      )
      // Open ring where it began, solid dot where it ended.
      ..drawCircle(pts.first, 7, Paint()..color = paper)
      ..drawCircle(
        pts.first,
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = ink,
      )
      ..drawCircle(pts.last, 9, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(RouteShapePainter old) =>
      old.route != route || old.ink != ink;
}
