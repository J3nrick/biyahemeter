import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/models/trip_record.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/theme/stock.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/features/history/history_provider.dart';
import 'package:biyahe_meter/features/meter/widgets/trip_summary_sheet.dart';
import 'package:biyahe_meter/services/analytics_service.dart';

/// Past trips, as the stubs you kept.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryProvider>();
    final text = Theme.of(context).textTheme;
    final snap = history.snapshot;
    final trips = history.filteredTrips;
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 640 ? (width - 600) / 2 : 20.0;
    final now = DateTime.now();

    final rows = <Widget>[];
    DateTime? day;
    for (final t in trips) {
      final d = DateUtils.dateOnly(t.endedAt);
      if (d != day) {
        day = d;
        rows.add(
          Padding(
            padding: EdgeInsets.fromLTRB(side, 22, side, 8),
            child: Text(_dayName(d, now), style: text.titleMedium),
          ),
        );
      }
      rows.add(_Stub(trip: t, side: side));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Past trips'),
        actions: [
          IconButton(
            tooltip: 'Export all as CSV',
            onPressed: history.trips.isEmpty ? null : history.exportCsv,
            icon: const Icon(CupertinoIcons.share),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(side, 10, side, 0),
              child: InkTabs<AnalyticsPeriod>(
                spread: true,
                options: const {
                  AnalyticsPeriod.today: 'Today',
                  AnalyticsPeriod.week: 'Week',
                  AnalyticsPeriod.month: 'Month',
                  AnalyticsPeriod.all: 'All',
                },
                value: history.period,
                onChanged: history.setPeriod,
              ),
            ),
            if (trips.isEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(side, 48, side, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      history.trips.isEmpty
                          ? 'No trips yet'
                          : 'No trips in this period',
                      style: text.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      history.trips.isEmpty
                          ? 'Start a trip and its ticket is kept here, on this '
                                'phone only.'
                          : 'Your older trips are under All.',
                      style: text.bodyLarge?.copyWith(
                        color: AppTheme.mutedOf(context),
                      ),
                    ),
                    const SizedBox(height: 20),
                    LineButton(
                      label: history.trips.isEmpty
                          ? 'Back to the map'
                          : 'Show all trips',
                      onPressed: () => history.trips.isEmpty
                          ? Navigator.pop(context)
                          : history.setPeriod(AnalyticsPeriod.all),
                    ),
                  ],
                ),
              )
            else ...[
              Padding(
                padding: EdgeInsets.fromLTRB(side, 18, side, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        money(snap.totalEarnings),
                        style: AppTheme.stencil(
                          46,
                          color: AppTheme.inkOf(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${snap.tripCount} ${snap.tripCount == 1 ? 'trip' : 'trips'}, '
                      '${snap.totalDistanceKm.toStringAsFixed(1)} km, '
                      '${snap.totalWaitingMinutes.toStringAsFixed(0)} min waiting',
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    Divider(color: AppTheme.ruleOf(context)),
                    LedgerRow('Gas used, estimated', money(snap.totalFuelCost)),
                    LedgerRow(
                      'Fares minus gas',
                      money(snap.netEarnings),
                      note: 'If you’re the one driving',
                    ),
                  ],
                ),
              ),
              ...rows,
            ],
            if (history.trips.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(side, 24, side, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.dangerOf(context),
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () async {
                      final ok = await confirm(
                        context,
                        title: 'Delete all trips?',
                        body:
                            'All ${history.trips.length} saved on this phone '
                            'are deleted for good.',
                        action: 'Delete all',
                      );
                      if (ok) await history.clearAll();
                    },
                    child: const Text('Delete all trips'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _dayName(DateTime d, DateTime now) {
    final days = DateUtils.dateOnly(now).difference(d).inDays;
    return switch (days) {
      0 => 'Today',
      1 => 'Yesterday',
      _ => DateFormat(
        d.year == now.year ? 'EEEE, MMMM d' : 'MMMM d, yyyy',
      ).format(d),
    };
  }
}

class _Stub extends StatelessWidget {
  final TripRecord trip;
  final double side;

  const _Stub({required this.trip, required this.side});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final print = Print.of(context, FarePreset.stockOf(trip.presetName));
    final split = trip.split;
    final small = text.bodySmall?.copyWith(
      color: print.ink,
      fontWeight: FontWeight.w500,
    );

    return Material(
      color: print.paper,
      shape: Border(bottom: BorderSide(color: print.rule)),
      child: InkWell(
        onTap: () => showPastTrip(context, trip),
        child: Padding(
          padding: EdgeInsets.fromLTRB(side, 12, side, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      FarePreset.signOf(trip.presetName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(color: print.ink),
                    ),
                    Text(
                      '${DateFormat('h:mm a').format(trip.endedAt)}, '
                      '${trip.distanceKm.toStringAsFixed(1)} km',
                      style: small,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    money(trip.totalFare),
                    style: AppTheme.stencil(23, color: print.ink),
                  ),
                  if (split != null)
                    Text('split by ${split.riders.length}', style: small),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
