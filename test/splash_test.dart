import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:biyahe_meter/core/brand/logo_paths.dart';
import 'package:biyahe_meter/features/onboarding/premium_splash_view.dart';

void main() {
  // Set SPLASH_OUT=<dir> to also dump the frames as PNGs for visual review.
  testWidgets('plays through: ready first, then finished, once each', (
    tester,
  ) async {
    final out = Platform.environment['SPLASH_OUT'];
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    final log = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: SplashScreen(
            onReady: () => log.add('ready'),
            onFinish: () => log.add('finish'),
          ),
        ),
      ),
    );

    const step = 33;
    for (var ms = 0; ms < SplashPainter.totalMs + 100; ms += step) {
      await tester.pump(const Duration(milliseconds: step));
      expect(tester.takeException(), isNull);
      if (ms < SplashPainter.restMs - step) expect(log, isEmpty);
      if (out == null) continue;
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$out/frame_${(ms ~/ step).toString().padLeft(3, '0')}.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
    expect(log, ['ready', 'finish']);
  });

  testWidgets('a tap skips, and still finishes only once', (tester) async {
    var finished = 0;
    await tester.pumpWidget(
      MaterialApp(home: SplashScreen(onFinish: () => finished++)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(SplashScreen));
    await tester.pump(const Duration(seconds: 6));
    expect(finished, 1);
  });

  testWidgets('reduced motion: a still logo, then on to the app', (
    tester,
  ) async {
    var finished = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: SplashScreen(onFinish: () => finished++),
        ),
      ),
    );
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump(const Duration(milliseconds: 750));
    expect(finished, 1);
  });

  test('every logo path parses to something inside the logo', () {
    final box = (Offset.zero & LogoPaths.size).inflate(1);
    for (final d in [
      LogoPaths.road,
      for (final l in LogoPaths.letters) l.d,
      for (final m in LogoPaths.meter) m.d,
    ]) {
      final b = LogoPaths.parse(d).getBounds();
      expect(b.isEmpty, isFalse);
      expect(box.expandToInclude(b), box);
    }
  });
}
