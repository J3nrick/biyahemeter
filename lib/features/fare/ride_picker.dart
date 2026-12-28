import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:biyahe_meter/core/models/fare_preset.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/theme/stock.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/features/fare/fare_matrix_provider.dart';
import 'package:biyahe_meter/features/meter/meter_provider.dart';

/// Opens the pad of tickets to change rides.
Future<void> pickRide(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (ctx) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.92,
    maxChildSize: 0.92,
    minChildSize: 0.5,
    builder: (ctx, scroll) => RidePad(
      controller: scroll,
      onPicked: () => Navigator.pop(ctx),
    ),
  ),
);

/// Every ride as a strip of its own ticket paper, torn from the same pad.
class RidePad extends StatelessWidget {
  final ScrollController? controller;
  final VoidCallback onPicked;

  const RidePad({super.key, required this.onPicked, this.controller});

  @override
  Widget build(BuildContext context) {
    final matrix = context.watch<FareMatrixProvider>();
    final text = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 640 ? (width - 600) / 2 : 20.0;

    return ListView(
      controller: controller,
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(side, 22, side, 16),
          child: Text('What are you riding?', style: text.headlineMedium),
        ),
        for (final p in FarePreset.presets)
          _RideStrip(
            preset: p,
            side: side,
            selected: p.id == matrix.presetId,
            onTap: () {
              tapFeedback();
              matrix.selectPreset(p.id);
              context.read<MeterProvider>().applyFareMatrix(matrix);
              onPicked();
            },
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(side, 18, side, 28),
          child: const RatesNotice(),
        ),
      ],
    );
  }
}

class _RideStrip extends StatelessWidget {
  final FarePreset preset;
  final double side;
  final bool selected;
  final VoidCallback onTap;

  const _RideStrip({
    required this.preset,
    required this.side,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final print = Print.of(context, preset.stock);
    final then = preset.isFuelBased
        ? 'plus gas'
        : 'then ${rate(preset.ratePerKm)}/km';

    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: print.paper,
        shape: Border(bottom: BorderSide(color: print.rule)),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(side, 13, side, 13),
            child: Row(
              children: [
                // Punched when it's the one in use.
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? print.ink : null,
                    border: Border.all(
                      color: print.ink.withValues(alpha: selected ? 1 : 0.5),
                      width: 1.5,
                    ),
                  ),
                  child: selected
                      ? Icon(
                          CupertinoIcons.checkmark_alt,
                          size: 17,
                          color: print.paper,
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          preset.sign,
                          style: AppTheme.stencil(24, color: print.ink),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        preset.description,
                        style: text.bodySmall?.copyWith(
                          color: print.ink,
                          height: 1.25,
                        ),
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
                      style: AppTheme.stencil(24, color: print.ink),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      then,
                      style: text.bodySmall?.copyWith(
                        color: print.ink,
                        height: 1.25,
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
          '${FarePreset.ratesAsOf}. Biyahe Meter is not affiliated with or '
          'endorsed by the LTFRB, and is not a substitute for a sealed '
          'taximeter.',
          style: text.bodySmall,
        ),
        TextButton.icon(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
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
