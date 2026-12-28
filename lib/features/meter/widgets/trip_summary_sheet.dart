import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:biyahe_meter/core/models/trip_record.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/utils/trip_calculator.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/features/history/history_provider.dart';
import 'package:biyahe_meter/features/meter/meter_provider.dart';
import 'package:biyahe_meter/features/meter/widgets/trip_card.dart';
import 'package:biyahe_meter/features/split/barkada_provider.dart';
import 'package:biyahe_meter/features/split/split_screen.dart';
import 'package:biyahe_meter/services/receipt_service.dart';

/// What to do with the meter after the summary closes.
enum TripNext { keep, resume, finish }

Future<TripNext> showTripSummarySheet(BuildContext context) async {
  final meter = context.read<MeterProvider>();
  final history = context.read<HistoryProvider>();
  if (meter.tripStartedAt == null) return TripNext.keep;

  final breakdown = meter.lastBreakdown;
  final fuelLiters = TripCalculator.estimateFuelLiters(
    distanceKm: meter.distanceKm,
    kmPerLiter: meter.kmPerLiter,
  );
  final fuelCost = TripCalculator.estimateFuelCost(
    distanceKm: meter.distanceKm,
    kmPerLiter: meter.kmPerLiter,
    gasPricePerLiter: meter.gasPricePerLiter,
  );

  final trip = TripRecord(
    // The meter's own id: resuming and stopping again updates this entry.
    id: meter.tripId ?? const Uuid().v4(),
    startedAt: meter.tripStartedAt!,
    endedAt: meter.tripEndedAt ?? DateTime.now(),
    distanceKm: meter.distanceKm,
    waitingMinutes: meter.waitingMinutes,
    totalFare: meter.totalFare,
    baseFare: breakdown?.flagdown ?? meter.baseFare,
    distanceFare: breakdown?.distanceFare ?? 0,
    waitingFare: breakdown?.waitingFare ?? 0,
    discountPercent: breakdown?.discountPercent ?? 0,
    discountAmount: breakdown?.discountAmount ?? 0,
    fuelLiters: fuelLiters,
    fuelCost: fuelCost,
    presetName: meter.activePreset.name,
    discountApplied: meter.discountEnabled,
    perPassenger: meter.activePreset.perPassenger,
    startLat: meter.tripStartPosition?.latitude,
    startLng: meter.tripStartPosition?.longitude,
    endLat: meter.currentPosition?.latitude,
    endLng: meter.currentPosition?.longitude,
    split: history.splitOf(meter.tripId),
  );

  // Copied now: the meter clears its route when the next trip starts.
  final route = meter.routePoints.toList();
  try {
    await history.addTrip(trip);
  } catch (_) {
    // Storage full or blocked: still show the fare, it's what matters now.
  }

  if (!context.mounted) return TripNext.keep;
  final next = await _open<TripNext>(
    context,
    TripSheet(
      trip: trip,
      route: route,
      bottom: (ctx) => Row(
        children: [
          Expanded(
            child: SoftButton(
              onPage: true,
              label: 'Keep riding',
              onPressed: () => Navigator.pop(ctx, TripNext.resume),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SolidButton(
              label: 'Done',
              onPressed: () => Navigator.pop(ctx, TripNext.finish),
            ),
          ),
        ],
      ),
    ),
  );
  // Swiped away: totals stay, so an accidental Stop costs nothing.
  return next ?? TripNext.keep;
}

/// A trip from the past, with the same things to do with it.
Future<void> showPastTrip(BuildContext context, TripRecord trip) {
  final history = context.read<HistoryProvider>();
  return _open<void>(
    context,
    TripSheet(
      trip: trip,
      bottom: (ctx) => Row(
        children: [
          Expanded(
            child: SoftButton(
              onPage: true,
              label: 'Delete trip',
              onPressed: () async {
                final ok = await confirm(
                  ctx,
                  title: 'Delete this trip?',
                  body: 'It comes off your totals too.',
                  action: 'Delete trip',
                );
                if (!ok) return;
                await history.deleteTrip(trip.id);
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SolidButton(
              label: 'Done',
              onPressed: () => Navigator.pop(ctx),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<T?> _open<T>(BuildContext context, Widget sheet) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (_) => FractionallySizedBox(heightFactor: 0.96, child: sheet),
    );

class TripSheet extends StatefulWidget {
  final TripRecord trip;
  final List<LatLng> route;
  final WidgetBuilder bottom;

  const TripSheet({
    super.key,
    required this.trip,
    required this.bottom,
    this.route = const [],
  });

  @override
  State<TripSheet> createState() => _TripSheetState();
}

class _TripSheetState extends State<TripSheet> {
  final _card = GlobalKey();

  TripRecord get trip => widget.trip;

  Future<void> _sharePicture(ReceiptService receipt) async {
    try {
      final boundary =
          _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await receipt.shareImage(trip, png!.buffer.asUint8List());
    } catch (_) {
      // Image capture or file sharing unsupported here: text always works.
      await receipt.shareSummaryText(trip);
    }
  }

  Future<void> _share() async {
    final receipt = context.read<ReceiptService>();
    final how = await showModalBottomSheet<Future<void> Function()>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                child: Text(
                  'Share as',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
              ),
              Group(
                indent: ActionRow.indent,
                onCard: AppTheme.isDark(ctx),
                children: [
                  ActionRow(
                    icon: CupertinoIcons.photo,
                    label: 'Picture',
                    note: 'This card. No map or coordinates on it',
                    onTap: () =>
                        Navigator.pop(ctx, () => _sharePicture(receipt)),
                  ),
                  ActionRow(
                    icon: CupertinoIcons.doc_text,
                    label: 'PDF',
                    note: 'For records and reimbursement',
                    onTap: () =>
                        Navigator.pop(ctx, () => receipt.sharePdf(trip)),
                  ),
                  ActionRow(
                    icon: CupertinoIcons.chat_bubble,
                    label: 'Message',
                    note: 'Includes a link to the route on Google Maps',
                    onTap: () => Navigator.pop(
                      ctx,
                      () => receipt.shareSummaryText(trip),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await how?.call();
  }

  @override
  Widget build(BuildContext context) {
    final barkada = context.watch<BarkadaProvider>();
    final saved = context.select<HistoryProvider, bool>(
      (h) => h.splitOf(trip.id) != null,
    );
    final splitLabel = saved
        ? 'See the split'
        : barkada.riding
        ? 'Split by ${barkada.count}'
        : 'Split fare';
    void split() => SplitScreen.open(context, trip);
    final discounted = trip.discountAmount > 0;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              RepaintBoundary(
                key: _card,
                child: TripCard(trip: trip, route: widget.route),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SoftButton(
              onPage: true,
                      label: splitLabel,
                      icon: CupertinoIcons.person_2,
                      onPressed: split,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SoftButton(
              onPage: true,
                      label: 'Share',
                      icon: CupertinoIcons.share,
                      onPressed: _share,
                    ),
                  ),
                ],
              ),
              Group(
                title: 'How it adds up',
                onCard: AppTheme.isDark(context),
                children: [
                  LedgerRow('Starting fare', money(trip.baseFare)),
                  LedgerRow('Distance', money(trip.distanceFare)),
                  if (trip.waitingFare > 0)
                    LedgerRow('Waiting', money(trip.waitingFare)),
                  if (discounted)
                    LedgerRow(
                      '${trip.discountPercent.toStringAsFixed(0)}% off',
                      '−${money(trip.discountAmount)}',
                    ),
                ],
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: widget.bottom(context),
          ),
        ),
      ],
    );
  }
}
