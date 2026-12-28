import 'package:flutter/material.dart';
import 'package:biyahe_meter/core/brand/logo_paths.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';

/// Side view of each ride, drawn for the app so a jeepney looks like one.
class RideIcon extends StatelessWidget {
  final FarePresetId ride;
  final Color color;
  final double height;

  const RideIcon(this.ride, {super.key, required this.color, this.height = 24});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(height * _box.width / _box.height, height),
      painter: _RidePainter(ride, color),
    ),
  );

  static const _box = Size(64, 40);
}

typedef _Art = ({String body, List<String> glass, List<Offset> wheels});

const _sedan =
    'M3 29 L3 23.5 Q3 20.6 6.4 20 L15.5 18.2 L22 11 Q23.8 9 26.6 9 L38.4 9 '
    'Q41.2 9 43.2 10.9 L50.6 18 L57 19.4 Q61 20.4 61 24.4 L61 27.4 '
    'Q61 29 59.4 29 Z';
const _sedanGlass = [
  'M20.6 18 L25 13.2 Q25.8 12.4 27 12.4 L31.2 12.4 L31.2 18 Z',
  'M34 12.4 L38.2 12.4 Q39.6 12.4 40.6 13.3 L45.4 18 L34 18 Z',
];
const _sedanWheels = [Offset(16.5, 29), Offset(47.5, 29)];

const Map<FarePresetId, _Art> _art = {
  FarePresetId.regularTaxi: (
    body:
        '$_sedan M27.4 7.4 L28.4 4.4 Q28.7 3.6 29.6 3.6 L36 3.6 '
        'Q36.9 3.6 37.2 4.4 L38.2 7.4 Z',
    glass: _sedanGlass,
    wheels: _sedanWheels,
  ),
  FarePresetId.tnvs: (
    body: _sedan,
    glass: _sedanGlass,
    wheels: _sedanWheels,
  ),
  FarePresetId.tnvsHatchback: (
    body:
        'M5 29 L5 23.5 Q5 20.6 8.4 20 L17 18.2 L23.4 11 Q25.2 9 28 9 '
        'L45.4 9 Q48.6 9 50 11.8 L54.4 19.6 Q57 21.4 57 24.8 L57 27.4 '
        'Q57 29 55.4 29 Z',
    glass: [
      'M22 18 L26.4 13.2 Q27.2 12.4 28.4 12.4 L33.4 12.4 L33.4 18 Z',
      'M36.2 12.4 L44.8 12.4 Q46.2 12.4 46.9 13.6 L49.4 18 L36.2 18 Z',
    ],
    wheels: [Offset(17.5, 29), Offset(45.5, 29)],
  ),
  FarePresetId.tnvsSuv: (
    body:
        'M3 29 L3 21.4 Q3 18.4 6.2 17.9 L13.6 16.6 L19.2 8.8 Q20.6 7 23 7 '
        'L54 7 Q57 7 57.9 9.8 L61 19 L61 27.4 Q61 29 59.4 29 Z',
    glass: [
      'M18.2 16.6 L22 11.2 Q22.6 10.4 23.6 10.4 L29.6 10.4 L29.6 16.6 Z',
      'M32.2 10.4 L42 10.4 L42 16.6 L32.2 16.6 Z',
      'M44.6 10.4 L53.2 10.4 Q54.4 10.4 54.8 11.6 L56.4 16.6 L44.6 16.6 Z',
    ],
    wheels: [Offset(16.5, 29), Offset(48.5, 29)],
  ),
  FarePresetId.jeepney: (
    body:
        'M2.6 29 L2.6 21 Q2.6 18.8 4.8 18.8 L14.4 18.8 L16.8 9.2 Q17.4 7 19.6 7 '
        'L59.4 7 Q61.6 7 61.6 9.2 L61.6 27.4 Q61.6 29 60 29 Z '
        'M5.6 18.8 L5.6 14.6 L7.6 14.6 L7.6 18.8 Z '
        'M10 18.8 L10 14.6 L12 14.6 L12 18.8 Z '
        'M22 7 L22 3.6 L57 3.6 L57 7 L55 7 L55 5.4 L24 5.4 L24 7 Z',
    glass: [
      'M19 18 L20.6 11.4 Q20.8 10.6 21.6 10.6 L26 10.6 L26 18 Z',
      'M28.4 10.6 L35.4 10.6 L35.4 16.4 L28.4 16.4 Z',
      'M37.8 10.6 L44.8 10.6 L44.8 16.4 L37.8 16.4 Z',
      'M47.2 10.6 L54.2 10.6 L54.2 16.4 L47.2 16.4 Z',
      'M19 21.2 L58.4 21.2 L58.4 22.6 L19 22.6 Z',
    ],
    wheels: [Offset(12.5, 29), Offset(49.5, 29)],
  ),
  FarePresetId.modernJeepney: (
    body:
        'M3 29 L3 15.6 Q3 5.6 12.4 5.6 L57 5.6 Q61 5.6 61 9.6 L61 27.4 '
        'Q61 29 59.4 29 Z',
    glass: [
      'M6.4 17.6 L6.4 15.6 Q6.4 9 12.4 9 L16 9 L16 17.6 Z',
      'M18.6 9 L25.6 9 L25.6 25.4 L18.6 25.4 Z',
      'M28.2 9 L36.8 9 L36.8 16 L28.2 16 Z',
      'M39.4 9 L48 9 L48 16 L39.4 16 Z',
      'M50.6 9 L56.4 9 Q57.6 9 57.6 10.2 L57.6 16 L50.6 16 Z',
    ],
    wheels: [Offset(12.6, 29), Offset(48.5, 29)],
  ),
  FarePresetId.tricycle: (
    body:
        'M25.4 28 L25.4 8.6 Q25.4 5.6 28.4 5.6 L50.4 5.6 Q55 5.6 56.6 10 '
        'L60.4 20.6 L60.4 26 Q60.4 28 58.4 28 Z '
        'M9.4 29.4 L15 12.6 L12.6 12.6 Q11.4 12.6 11.4 11.4 '
        'Q11.4 10.2 12.6 10.2 L19.4 10.2 Q20.6 10.2 20.6 11.4 '
        'Q20.6 12.6 19.4 12.6 L17.8 12.6 L16.8 15.6 L23.6 17.6 L23.6 26 '
        'L16.8 26 L15 21 L12 30.2 Z',
    glass: [
      'M28.8 17 L28.8 10.2 Q28.8 9 30 9 L38 9 L38 17 Z',
      'M40.6 9 L49.8 9 Q52.4 9 53.3 11.2 L55.6 17 L40.6 17 Z',
    ],
    wheels: [Offset(10.2, 29.4), Offset(45.5, 29.4)],
  ),
  FarePresetId.fuelBased: (
    body:
        'M17 33.6 L17 9.4 Q17 5.6 20.8 5.6 L35.2 5.6 Q39 5.6 39 9.4 '
        'L39 33.6 Z M14 33.6 L42 33.6 L42 36.4 L14 36.4 Z '
        'M41 17 Q46.6 17 46.6 22 L46.6 27 Q46.6 28.6 48 28.6 '
        'Q49.4 28.6 49.4 27 L49.4 16.4 Q49.4 15 48.4 14 L43.4 9 L45.4 7 '
        'L51 12.6 Q52.2 13.8 52.2 15.6 L52.2 27 Q52.2 31.4 48 31.4 '
        'Q43.8 31.4 43.8 27 L43.8 22 Q43.8 19.8 41 19.8 Z',
    glass: [
      'M20.6 10.6 Q20.6 9.2 22 9.2 L34 9.2 Q35.4 9.2 35.4 10.6 L35.4 17 '
          'L20.6 17 Z',
    ],
    wheels: [],
  ),
};

class _RidePainter extends CustomPainter {
  _RidePainter(this.ride, this.color);
  final FarePresetId ride;
  final Color color;

  static final _cache = <FarePresetId, Path>{};

  /// Body with the wheel arches cut out, then windows and wheels. Even-odd, so
  /// a shape inside the body is a hole and one outside it is solid.
  static Path _pathOf(FarePresetId ride) => _cache.putIfAbsent(ride, () {
    final art = _art[ride]!;
    var p = LogoPaths.parse(art.body);
    if (art.wheels.isNotEmpty) {
      final arches = Path();
      for (final w in art.wheels) {
        arches.addOval(Rect.fromCircle(center: w, radius: 6.6));
      }
      p = Path.combine(PathOperation.difference, p, arches);
    }
    final all = Path()
      ..fillType = PathFillType.evenOdd
      ..addPath(p, Offset.zero);
    for (final g in art.glass) {
      all.addPath(LogoPaths.parse(g), Offset.zero);
    }
    for (final w in art.wheels) {
      all.addOval(Rect.fromCircle(center: w, radius: 4.7));
    }
    return all;
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.height / RideIcon._box.height)
      ..drawPath(_pathOf(ride), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RidePainter old) =>
      old.ride != ride || old.color != color;
}
