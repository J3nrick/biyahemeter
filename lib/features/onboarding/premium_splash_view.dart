import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:biyahe_meter/core/brand/logo_paths.dart';

/// Screen 1: the splash. "The road is the meter."
///
/// 1. A headlight drives along the logo's blue road, laying it down as it goes.
/// 2. BIYAHE rises out of the road, each letter as the car passes it.
/// 3. METER spins like a taximeter: digits roll and click into letters.
/// 4. [SplashIris] opens the app with a GPS ping (see main.dart).
///
/// First launch ~1.5 s to the hand-off, repeat launches ([quick]) ~0.9 s.
/// Tap anywhere to skip. Reduced motion shows the finished logo, still.
///
/// PERFORMANCE: one [CustomPainter] repainted by the controller. Everything is
/// vector fills parsed once; glows are gradients. No layers, blurs or images.
class SplashScreen extends StatefulWidget {
  /// The logo is complete and still: a safe moment to build the next screen,
  /// so its first-frame cost never lands in the middle of an animation.
  final VoidCallback? onReady;

  /// Time to show the app. Called once, also when skipped.
  final VoidCallback? onFinish;

  /// Repeat launches: same sequence, played faster.
  final bool quick;

  const SplashScreen({
    super.key,
    this.onReady,
    this.onFinish,
    this.quick = false,
  });

  /// Same flat navy as the native and web launch screens, so there's no blink.
  static const navy = Color(0xFF060D20);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  Timer? _still;
  bool _started = false;
  bool _ready = false;
  bool _done = false;
  int _landed = 0;

  @override
  void initState() {
    super.initState();
    _anim =
        AnimationController(
            vsync: this,
            duration: Duration(
              milliseconds: (SplashPainter.totalMs * (widget.quick ? 0.62 : 1))
                  .round(),
            ),
          )
          ..addListener(_onTick)
          ..addStatusListener((s) {
            if (s == AnimationStatus.completed) _finish();
          });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim.value = SplashPainter.restMs / SplashPainter.totalMs;
      _still = Timer(const Duration(milliseconds: 700), _finish);
    } else {
      _anim.forward();
    }
  }

  void _onTick() {
    final ms = _anim.value * SplashPainter.totalMs;
    if (!_ready && ms >= SplashPainter.restMs) {
      _ready = true;
      // Not during this frame's build phase.
      scheduleMicrotask(() {
        if (mounted) widget.onReady?.call();
      });
    }
    // One click per METER letter, like the drums of a real meter.
    if (!kIsWeb && _anim.isAnimating) {
      final landed = SplashPainter.lettersLanded(ms);
      if (landed > _landed) {
        _landed = landed;
        HapticFeedback.selectionClick().ignore();
      }
    }
  }

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    _still?.cancel();
    widget.onFinish?.call();
  }

  @override
  void dispose() {
    _still?.cancel();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: SplashScreen.navy,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Semantics(
        container: true,
        label: 'Biyahe Meter',
        onTapHint: 'Skip',
        onTap: _finish,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _finish,
          child: ExcludeSemantics(
            child: ColoredBox(
              color: SplashScreen.navy,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: SplashPainter(_anim),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double _seg(double ms, double a, double b, [Curve curve = Curves.linear]) =>
    curve.transform(((ms - a) / (b - a)).clamp(0.0, 1.0));

@visibleForTesting
class SplashPainter extends CustomPainter {
  SplashPainter(this.anim) : super(repaint: anim);

  final Animation<double> anim;

  static const double totalMs = 1560;

  /// Everything has landed (also the still frame for reduced motion).
  static const double restMs = 1290;

  // The drive.
  static const double _driveEnd = 880;
  static const double _driveFrom = -90, _driveTo = 1330;
  static const _driveCurve = Cubic(0.45, 0.05, 0.35, 1);

  // METER's drums.
  static const double _rollStart = 420, _rollStep = 90, _rollMs = 460;

  static const _white = Color(0xFFFFFFFF);
  static const _road = Color(0xFF2FB6F8);
  static const _cyan = Color(0xFF41D1FF);
  static const _tagline = 'Sakay na.';

  static final Path _roadPath = LogoPaths.parse(LogoPaths.road);
  static final List<Path> _letters = [
    for (final l in LogoPaths.letters) LogoPaths.parse(l.d),
  ];
  static final List<Path> _meter = [
    for (final s in LogoPaths.meter) LogoPaths.parse(s.d),
  ];
  static final List<Path> _digits = [
    for (final d in LogoPaths.digits) LogoPaths.parse(d),
  ];

  /// When the headlight reaches [x], per letter (inverting the drive curve).
  static final List<double> _riseAt = [
    for (final l in LogoPaths.letters) _timeAt(l.centerX),
  ];

  static double _headAt(double ms) =>
      _driveFrom + (_driveTo - _driveFrom) * _seg(ms, 0, _driveEnd, _driveCurve);

  static double _timeAt(double x) {
    var lo = 0.0, hi = _driveEnd;
    for (var i = 0; i < 24; i++) {
      final mid = (lo + hi) / 2;
      _headAt(mid) < x ? lo = mid : hi = mid;
    }
    return hi;
  }

  static int lettersLanded(double ms) => LogoPaths.meter.indexed
      .where((s) => ms >= _rollStart + s.$1 * _rollStep + _rollMs * 0.8)
      .length;

  final Paint _fill = Paint()..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Size size) {
    final ms = anim.value * totalMs;
    final logoW = (size.width * (size.width >= 600 ? 0.42 : 0.76)).clamp(
      220.0,
      460.0,
    );
    final s = logoW / LogoPaths.bounds.width;
    final center = Offset(size.width / 2, size.height * 0.47);

    _paintBackdrop(canvas, size, center, logoW, _seg(ms, 0, 900));

    canvas.save();
    // A slow push-in keeps the frame alive while the logo builds.
    final push = 0.965 + 0.035 * _seg(ms, 0, restMs, Curves.easeOutCubic);
    canvas
      ..translate(center.dx, center.dy)
      ..scale(s * push)
      ..translate(-LogoPaths.bounds.center.dx, -LogoPaths.bounds.center.dy);
    _paintLetters(canvas, ms);
    _paintRoad(canvas, ms);
    _paintMeter(canvas, ms);
    _paintHeadlight(canvas, ms);
    canvas.restore();

    _paintTagline(canvas, center, logoW, _seg(ms, 950, 1230, Curves.easeOut));
  }

  void _paintBackdrop(
    Canvas canvas,
    Size size,
    Offset center,
    double logoW,
    double t,
  ) {
    if (t <= 0) return;
    final r = logoW * 1.15;
    _fill
      ..color = _white
      ..shader = ui.Gradient.radial(center, r, [
        const Color(0xFF123065).withValues(alpha: 0.75 * t),
        const Color(0x00123065),
      ]);
    canvas.drawCircle(center, r, _fill);
    _fill.shader = null;
  }

  void _paintLetters(Canvas canvas, double ms) {
    canvas.save();
    // Letters come up from behind the road; the road is painted over the edge.
    canvas.clipRect(const Rect.fromLTRB(-200, -400, 1500, 386));
    for (var i = 0; i < _letters.length; i++) {
      final t0 = _riseAt[i];
      if (ms <= t0) continue;
      final rise = _seg(ms, t0, t0 + 430, const Cubic(0.22, 1.45, 0.36, 1));
      // Lit by the headlight as it passes, then settles to white.
      final lit = 1 - _seg(ms, t0 + 60, t0 + 420, Curves.easeOut);
      _fill.color = Color.lerp(_white, _cyan, lit * 0.85)!;
      canvas
        ..save()
        ..translate(0, (1 - rise) * 300);
      canvas.drawPath(_letters[i], _fill);
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintRoad(Canvas canvas, double ms) {
    final head = _headAt(ms);
    _fill.color = _road;
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(-100, 340, math.max(head, -100), 460))
      ..drawPath(_roadPath, _fill)
      ..restore();
    // Lane dashes flip on as the car reaches them.
    for (final (x, y, w, h) in LogoPaths.dashes) {
      if (head < x) break;
      final t = _seg(head, x, x + 130, Curves.easeOutBack);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, y),
            width: w,
            height: math.max(0.1, h * t),
          ),
          Radius.circular(math.min(w, h) * 0.22),
        ),
        _fill,
      );
    }
  }

  void _paintMeter(Canvas canvas, double ms) {
    const row = 66.0;
    for (var i = 0; i < _meter.length; i++) {
      final slot = LogoPaths.meter[i];
      final start = _rollStart + i * _rollStep;
      if (ms < start) break;
      final t = _seg(ms, start, start + _rollMs, const Cubic(0.16, 1, 0.3, 1));
      _fill.color = _cyan.withValues(alpha: _seg(ms, start, start + 90));
      if (t >= 1) {
        canvas.drawPath(_meter[i], _fill);
        continue;
      }
      // Five digits roll past, then the letter lands on the last row.
      const rows = 5;
      final pos = t * rows;
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTRB(
            slot.x - 6,
            LogoPaths.meterTop - 4,
            slot.x + slot.width + 12,
            LogoPaths.meterBaseline + 4,
          ),
        );
      for (var r = pos.floor(); r <= pos.floor() + 1 && r <= rows; r++) {
        final dy = (r - pos) * row;
        canvas.save();
        if (r == rows) {
          canvas
            ..translate(0, dy)
            ..drawPath(_meter[i], _fill);
        } else {
          canvas
            ..translate(
              slot.x + slot.width / 2 - 2,
              LogoPaths.meterBaseline + dy,
            )
            ..drawPath(_digits[(i * 7 + r * 3 + 4) % 10], _fill);
        }
        canvas.restore();
      }
      canvas.restore();
    }
  }

  void _paintHeadlight(Canvas canvas, double ms) {
    if (ms >= _driveEnd + 160) return;
    final x = _headAt(ms);
    final a =
        _seg(ms, 0, 90) * (1 - _seg(ms, _driveEnd - 200, _driveEnd + 160));
    if (a <= 0) return;
    const y = 398.0;

    // Beam thrown ahead of the car.
    final beam = Path()
      ..moveTo(x, y - 7)
      ..lineTo(x + 330, y - 88)
      ..lineTo(x + 330, y + 46)
      ..lineTo(x, y + 7)
      ..close();
    _fill
      ..color = _white
      ..shader = ui.Gradient.linear(Offset(x, y), Offset(x + 330, y), [
        const Color(0xFFBFEBFF).withValues(alpha: 0.42 * a),
        const Color(0x00BFEBFF),
      ]);
    canvas.drawPath(beam, _fill);

    // Tail light streak behind it.
    _fill.shader = ui.Gradient.linear(Offset(x - 260, y), Offset(x, y), [
      const Color(0x00FFFFFF),
      _white.withValues(alpha: 0.85 * a),
    ]);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(x - 260, y - 5, x, y + 5),
        const Radius.circular(5),
      ),
      _fill,
    );

    // The lamp.
    _fill.shader = ui.Gradient.radial(
      Offset(x, y),
      92,
      [
        _white.withValues(alpha: a),
        const Color(0xFF8FE3FF).withValues(alpha: 0.55 * a),
        const Color(0x0041D1FF),
      ],
      const [0.0, 0.18, 1.0],
    );
    canvas.drawCircle(Offset(x, y), 92, _fill);
    _fill.shader = null;
  }

  void _paintTagline(Canvas canvas, Offset center, double logoW, double t) {
    if (t <= 0) return;
    final fontSize = (logoW * 0.056).clamp(14.0, 22.0);
    final tp = TextPainter(
      text: TextSpan(
        text: _tagline,
        style: TextStyle(
          fontFamily: 'Inter',
          color: _white.withValues(alpha: 0.78 * t),
          fontSize: fontSize,
          fontWeight: FontWeight.w500,
          letterSpacing: fontSize * 0.08,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(
        center.dx - tp.width / 2,
        center.dy + logoW * 0.235 + (1 - t) * 8,
      ),
    );
    tp.dispose();
  }

  @override
  bool shouldRepaint(SplashPainter old) => old.anim != anim;
}

/// Opens [child] over the splash with a GPS ping: a cyan ring that grows from
/// where the map's location dot sits, with the app inside it.
class SplashIris extends StatelessWidget {
  const SplashIris({super.key, required this.animation, required this.child});

  /// 0 = hidden (but built and laid out), 1 = fully open.
  final Animation<double> animation;
  final Widget child;

  /// MapWidget keeps the dot this far above centre, clear of the fare sheet.
  static const double _dotLift = 140;

  static Offset _origin(Size s) => Offset(s.width / 2, s.height / 2 - _dotLift);

  static double _radius(Size s, double t) {
    final o = _origin(s);
    final far = math.max(o.dy.abs(), (s.height - o.dy).abs());
    return Offset(s.width / 2, far).distance *
        const Cubic(0.55, 0, 0.3, 1).transform(t);
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _PingPainter(animation),
      child: ClipPath(clipper: _IrisClipper(animation), child: child),
    );
  }
}

class _IrisClipper extends CustomClipper<Path> {
  _IrisClipper(this.t) : super(reclip: t);
  final Animation<double> t;

  @override
  Path getClip(Size size) {
    if (t.value >= 1) return Path()..addRect(Offset.zero & size);
    return Path()..addOval(
      Rect.fromCircle(
        center: SplashIris._origin(size),
        radius: SplashIris._radius(size, t.value),
      ),
    );
  }

  @override
  bool shouldReclip(_IrisClipper old) => old.t != t;
}

class _PingPainter extends CustomPainter {
  _PingPainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v <= 0 || v >= 1) return;
    final o = SplashIris._origin(size);
    final r = SplashIris._radius(size, v);
    final p = Paint()..style = PaintingStyle.stroke;
    final fade = 1 - v * v;
    for (final (grow, width, alpha) in const [
      (0.0, 5.0, 1.0),
      (7.0, 16.0, 0.28),
      (34.0, 2.0, 0.5),
      (78.0, 1.2, 0.25),
    ]) {
      p
        ..strokeWidth = width
        ..color = const Color(0xFF41D1FF).withValues(alpha: alpha * fade);
      canvas.drawCircle(o, r + grow * (0.3 + v), p);
    }
  }

  @override
  bool shouldRepaint(_PingPainter old) => old.t != t;
}
