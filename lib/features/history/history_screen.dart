import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:biyahe_meter/core/brand/ride_icon.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/models/trip_record.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/core/widgets/navy_panel.dart';
import 'package:biyahe_meter/features/history/history_provider.dart';
import 'package:biyahe_meter/features/meter/widgets/rolling_fare.dart';
import 'package:biyahe_meter/features/meter/widgets/trip_summary_sheet.dart';
import 'package:biyahe_meter/services/analytics_service.dart';

/// Past trips, by day, with what they came to.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryProvider>();
    final text = Theme.of(context).textTheme;
    final snap = history.snapshot;
    final trips = history.filteredTrips;
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 640 ? (width - 600) / 2 : 16.0;
    final now = DateTime.now();

    final days = <DateTime, List<TripRecord>>{};
    for (final t in trips) {
      (days[DateUtils.dateOnly(t.endedAt)] ??= []).add(t);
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
              padding: EdgeInsets.fromLTRB(side, 8, side, 0),
              child: Segments<AnalyticsPeriod>(
                onPage: true,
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
                padding: EdgeInsets.fromLTRB(side + 4, 48, side + 4, 0),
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
                          ? 'Every trip you finish is kept here, on this phone '
                                'only.'
                          : 'Your older trips are under All.',
                      style: text.bodyLarge?.copyWith(
                        color: AppTheme.mutedOf(context),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SoftButton(
                      onPage: true,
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
            else
              Padding(
                padding: EdgeInsets.fromLTRB(side, 14, side, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Total(snap),
                    const SizedBox(height: 12),
                    Group(
                      children: [
                        LedgerRow(
                          'Gas used, estimated',
                          money(snap.totalFuelCost),
                        ),
                        LedgerRow(
                          'Fares minus gas',
                          money(snap.netEarnings),
                          note: 'If you’re the one driving',
                        ),
                      ],
                    ),
                    for (final MapEntry(key: day, value: list) in days.entries)
                      Group(
                        title: _dayName(day, now),
                        indent: 70,
                        children: [for (final t in list) _TripRow(t)],
                      ),
                  ],
                ),
              ),
            if (history.trips.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(side, 20, side, 0),
                child: Align(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.dangerOf(context),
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

/// What the period came to.
class _Total extends StatelessWidget {
  final AnalyticsSnapshot snap;
  const _Total(this.snap);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return NavyPanel(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 50,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: MediaQuery.withNoTextScaling(
                child: RollingFare(
                  text: money(snap.totalEarnings),
                  style: AppTheme.figure(50, color: Colors.white),
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '${snap.tripCount} ${snap.tripCount == 1 ? 'trip' : 'trips'}, '
            '${snap.totalDistanceKm.toStringAsFixed(1)} km, '
            '${snap.totalWaitingMinutes.toStringAsFixed(0)} min waiting',
            style: text.bodyMedium?.copyWith(
              color: NavyPanel.soft,
              fontFeatures: AppTheme.tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class _TripRow extends StatelessWidget {
  final TripRecord trip;
  const _TripRow(this.trip);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final preset = FarePreset.named(trip.presetName);
    final split = trip.split;
    final small = text.bodySmall?.copyWith(fontFeatures: AppTheme.tabular);

    return InkWell(
      onTap: () => showPastTrip(context, trip),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: preset == null
                  ? null
                  : RideIcon(
                      preset.id,
                      color: AppTheme.accentOf(context),
                      height: 27,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    FarePreset.signOf(trip.presetName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium,
                  ),
                  const SizedBox(height: 1),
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
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: AppTheme.tabular,
                  ),
                ),
                if (split != null)
                  Text('split by ${split.riders.length}', style: small),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
