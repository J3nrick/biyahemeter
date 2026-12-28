import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:biyahe_meter/core/brand/logo_paths.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/models/trip_record.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/features/split/fare_split.dart';

class ReceiptService {
  static const _ink = PdfColor.fromInt(0xFF121417);
  static const _muted = PdfColor.fromInt(0xFF5E6572);
  static const _navy = PdfColor.fromInt(0xFF0A1A3D);
  static const _soft = PdfColor.fromInt(0xFFC3CBDC);
  static const _rule = PdfColor.fromInt(0xFFE5E7EB);

  /// One A5 page: the fare on navy, the arithmetic under it.
  Future<Uint8List> buildPdfBytes(TripRecord trip) async {
    Future<pw.Font> font(String f) async =>
        pw.Font.ttf(await rootBundle.load('assets/fonts/$f.ttf'));
    final figure = await font('InterDisplay-600');
    final doc = pw.Document(
      title: 'Biyahe Meter trip',
      theme: pw.ThemeData.withFont(
        base: await font('Inter-400'),
        bold: await font('Inter-600'),
      ),
    );
    final day = DateFormat('MMMM d, yyyy');
    final time = DateFormat('h:mm a');
    const side = pw.EdgeInsets.symmetric(horizontal: 34);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: pw.EdgeInsets.zero,
        build: (context) => pw.DefaultTextStyle(
          style: const pw.TextStyle(color: _ink, fontSize: 11),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                color: _navy,
                padding: const pw.EdgeInsets.fromLTRB(34, 30, 34, 24),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.SvgImage(svg: _logoSvg, height: 40),
                    pw.SizedBox(height: 26),
                    pw.Text(
                      FarePreset.signOf(trip.presetName),
                      style: const pw.TextStyle(
                        fontSize: 13,
                        color: _soft,
                      ),
                    ),
                    pw.Text(
                      money(trip.totalFare),
                      style: pw.TextStyle(
                        font: figure,
                        fontSize: 46,
                        letterSpacing: -1.4,
                        color: PdfColors.white,
                      ),
                    ),
                    pw.Text(
                      '${day.format(trip.startedAt)}, '
                      '${time.format(trip.startedAt)} to '
                      '${time.format(trip.endedAt)}',
                      style: const pw.TextStyle(fontSize: 11, color: _soft),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
              pw.Padding(
                padding: side,
                child: pw.Column(
                  children: [
                    _row('Distance', '${trip.distanceKm.toStringAsFixed(2)} km'),
                    _row(
                      'Time',
                      '${trip.duration.inMinutes} min '
                          '${trip.duration.inSeconds % 60} s',
                    ),
                    _row(
                      'Waiting',
                      '${trip.waitingMinutes.toStringAsFixed(1)} min',
                    ),
                    pw.SizedBox(height: 14),
                    _row('Starting fare', money(trip.baseFare)),
                    _row('Distance', money(trip.distanceFare)),
                    _row('Waiting', money(trip.waitingFare)),
                    if (trip.discountApplied)
                      _row(
                        '${trip.discountPercent.toStringAsFixed(0)}% off',
                        '-${money(trip.discountAmount)}',
                      ),
                    _row('Total', money(trip.totalFare), bold: true),
                    if (trip.startPoint != null && trip.endPoint != null) ...[
                      pw.SizedBox(height: 14),
                      _row(
                        'From',
                        '${trip.startLat!.toStringAsFixed(5)}, '
                            '${trip.startLng!.toStringAsFixed(5)}',
                      ),
                      _row(
                        'To',
                        '${trip.endLat!.toStringAsFixed(5)}, '
                            '${trip.endLng!.toStringAsFixed(5)}',
                      ),
                    ],
                  ],
                ),
              ),
              pw.Spacer(),
              pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(34, 0, 34, 26),
                child: pw.Text(
                  'A fare estimate made with Biyahe Meter for the passenger’s '
                  'own records. Not an official receipt.',
                  style: const pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return doc.save();
  }

  static String get _logoSvg {
    final b = LogoPaths.bounds;
    String fill(String color, Iterable<String> d) =>
        '<g fill="$color">${[for (final p in d) '<path d="$p"/>'].join()}</g>';
    return '<svg xmlns="http://www.w3.org/2000/svg" '
        'viewBox="${b.left} ${b.top} ${b.width} ${b.height}">'
        '${fill('#FFFFFF', LogoPaths.letters.map((l) => l.d))}'
        '${fill('#41D1FF', LogoPaths.meter.map((m) => m.d))}'
        '${fill('#2FB6F8', [LogoPaths.road])}'
        '<g fill="#2FB6F8">'
        '${[for (final (x, y, w, h) in LogoPaths.dashes) '<rect x="${x - w / 2}" y="${y - h / 2}" width="$w" height="$h"/>'].join()}'
        '</g></svg>';
  }

  pw.Widget _row(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(
      fontWeight: bold ? pw.FontWeight.bold : null,
      fontSize: bold ? 14 : 11,
    );
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _rule, width: 0.7)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: style),
          pw.Text(value, style: style),
        ],
      ),
    );
  }

  Future<void> sharePdf(TripRecord trip) async {
    final bytes = await buildPdfBytes(trip);
    // From memory, not a temp file: dart:io doesn't exist on the web.
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            mimeType: 'application/pdf',
            name: 'biyahemeter_${trip.id}.pdf',
          ),
        ],
        subject: 'Biyahe Meter trip',
        text: _summaryText(trip),
      ),
    );
  }

  /// Shares the rendered trip card. `XFile.fromData` works on web too, and the
  /// caption leaves out GPS coordinates since cards get posted publicly.
  Future<void> shareImage(TripRecord trip, Uint8List png) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            png,
            mimeType: 'image/png',
            name: 'biyahemeter_trip_${trip.id}.png',
          ),
        ],
        subject: 'My ride',
        text:
            'My ride: ${money(trip.totalFare)} for '
            '${trip.distanceKm.toStringAsFixed(1)} km, measured with '
            'Biyahe Meter',
      ),
    );
  }

  Future<void> shareText(String text, {required String subject}) =>
      SharePlus.instance.share(ShareParams(text: text, subject: subject));

  /// The message for the group chat. No GPS coordinates.
  String splitText(TripRecord trip, FareSplit split, {String payTo = ''}) {
    final result = split.of(trip.bill);
    final payer = split.nameOf(split.payer);
    final buf = StringBuffer()
      ..writeln('Hatian sa biyahe 🚕')
      ..writeln(
        '${FarePreset.signOf(trip.presetName)}, '
        '${trip.distanceKm.toStringAsFixed(1)} km, '
        '${DateFormat('MMM d, h:mm a').format(trip.endedAt)}',
      )
      ..write('Total: ${money(result.toPay)}');
    if (split.extras > 0) {
      buf.write(' (with ${money(split.extras)} toll/parking/tip)');
    }
    buf.write('\n\n');
    for (var i = 0; i < split.riders.length; i++) {
      final r = split.riders[i];
      final notes = [
        if (i == split.payer) 'paid the driver',
        if (r.discounted && !trip.bill.alreadyDiscounted) '20% off',
        if (split.mode == SplitMode.byDropOff && r.dropOffKm != null)
          'off at ${r.dropOffKm!.toStringAsFixed(1)} km',
        if (r.settled && i != split.payer) 'settled ✅',
      ];
      buf.writeln(
        '• ${split.nameOf(i)}: ${money(result.shares[i])}'
        '${notes.isEmpty ? '' : ' (${notes.join(', ')})'}',
      );
    }
    if (payTo.isNotEmpty) buf.write('\nSend to $payer: $payTo\n');
    buf.write('\nSplit with Biyahe Meter');
    return buf.toString();
  }

  Future<void> shareSummaryText(TripRecord trip) async {
    await SharePlus.instance.share(
      ShareParams(
        text: _summaryText(trip),
        subject: 'My ride',
      ),
    );
  }

  String _summaryText(TripRecord trip) {
    final buf = StringBuffer()
      ..writeln(
        '${FarePreset.signOf(trip.presetName)}: ${money(trip.totalFare)}',
      )
      ..writeln(DateFormat('MMM d, yyyy, h:mm a').format(trip.startedAt))
      ..writeln(
        '${trip.distanceKm.toStringAsFixed(2)} km, '
        '${trip.duration.inMinutes} min, '
        '${trip.waitingMinutes.toStringAsFixed(0)} min waiting',
      );
    if (trip.startPoint != null && trip.endPoint != null) {
      buf.writeln(
        'Route: https://www.google.com/maps/dir/?api=1'
        '&origin=${trip.startLat},${trip.startLng}'
        '&destination=${trip.endLat},${trip.endLng}',
      );
    }
    buf.write('Estimated with Biyahe Meter');
    return buf.toString();
  }
}
