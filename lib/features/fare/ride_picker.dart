import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:biyahe_meter/core/brand/ride_icon.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/features/fare/fare_matrix_provider.dart';
import 'package:biyahe_meter/features/meter/meter_provider.dart';

/// Opens the list of rides.
Future<void> pickRide(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (ctx) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.94,
    maxChildSize: 0.94,
    minChildSize: 0.5,
    builder: (ctx, scroll) => RideList(
      inSheet: true,
      controller: scroll,
      onPicked: () => Navigator.pop(ctx),
    ),
  ),
);

/// Every ride with its rates; the one in use is marked.
class RideList extends StatelessWidget {
  final ScrollController? controller;
  final VoidCallback onPicked;


  /// In a bottom sheet rather than a page of its own.
  final bool inSheet;

  const RideList({
    super.key,
    required this.onPicked,
    this.controller,
    this.inSheet = false,
  });

  @override
  Widget build(BuildContext context) {
    final matrix = context.watch<FareMatrixProvider>();
    final text = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 640 ? (width - 600) / 2 : 16.0;

    return ListView(
      controller: controller,
      padding: EdgeInsets.fromLTRB(side, 26, side, 28),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Text('What are you riding?', style: text.headlineMedium),
        ),
        Group(
          indent: 80,
          // At night a sheet is card-coloured itself, so the list steps up.
          onCard: inSheet && AppTheme.isDark(context),
          children: [
            for (final p in FarePreset.presets)
              _RideRow(
                preset: p,
                selected: p.id == matrix.presetId,
                onTap: () {
                  tapFeedback();
                  matrix.selectPreset(p.id);
                  context.read<MeterProvider>().applyFareMatrix(matrix);
                  onPicked();
                },
              ),
          ],
        ),
        const SizedBox(height: 18),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: RatesNotice(),
        ),
      ],
    );
  }
}

class _RideRow extends StatelessWidget {
  final FarePreset preset;
  final bool selected;
  final VoidCallback onTap;

  const _RideRow({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = AppTheme.accentOf(context);
    final then = preset.isFuelBased
        ? 'plus gas'
        : 'then ${rate(preset.ratePerKm)}/km';

    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected
            ? accent.withValues(alpha: AppTheme.isDark(context) ? 0.18 : 0.08)
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
            child: Row(
              children: [
                RideIcon(
                  preset.id,
                  color: selected ? accent : AppTheme.inkOf(context),
                  height: 33,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        preset.sign,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: selected ? accent : null,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        preset.description,
                        style: text.bodySmall?.copyWith(height: 1.3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      rate(preset.flagdown),
                      style: AppTheme.figure(
                        19,
                        color: selected ? accent : AppTheme.inkOf(context),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      then,
                      style: text.bodySmall?.copyWith(
                        height: 1.2,
                        fontFeatures: AppTheme.tabular,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Store policy: fares taken from a government agency need their source and a
/// note that the app isn't the agency's.
class RatesNotice extends StatelessWidget {
  const RatesNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Estimates based on LTFRB fares announced for '
          '${FarePreset.ratesAsOf}. TNVS fares leave out surge and pick-up '
          'fees, and tricycle fares differ by town: change them in Settings. '
          'Biyahe Meter is not affiliated with or '
          'endorsed by the LTFRB, and is not a substitute for a sealed '
          'taximeter.',
          style: text.bodySmall,
        ),
        TextButton.icon(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            overlayColor: Colors.transparent,
          ),
          icon: const Icon(CupertinoIcons.arrow_up_right_square, size: 18),
          label: const Text('Check official rates at ltfrb.gov.ph'),
          onPressed: () => launchUrl(
            Uri.parse('https://ltfrb.gov.ph'),
            mode: LaunchMode.externalApplication,
          ),
        ),
      ],
    );
  }
}
