import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:biyahe_meter/core/app_info.dart';
import 'package:biyahe_meter/core/brand/brand_mark.dart';
import 'package:biyahe_meter/core/brand/ride_icon.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/theme/theme_provider.dart';
import 'package:biyahe_meter/core/utils/money.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/features/fare/fare_matrix_provider.dart';
import 'package:biyahe_meter/features/fare/ride_picker.dart';
import 'package:biyahe_meter/features/meter/meter_provider.dart';
import 'package:biyahe_meter/features/settings/privacy_screen.dart';
import 'package:biyahe_meter/services/map_cache_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final meter = context.watch<MeterProvider>();
    final matrix = context.watch<FareMatrixProvider>();
    final theme = context.watch<ThemeProvider>();
    final cache = context.watch<MapCacheService>();
    final text = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 640 ? (width - 600) / 2 : 16.0;
    final preset = meter.activePreset;
    final changed = (meter.baseFare - preset.flagdown).abs() > 0.004;

    final chevron = Icon(
      CupertinoIcons.chevron_right,
      size: 16,
      color: AppTheme.mutedOf(context),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          side,
          8,
          side,
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          Group(
            children: [
              InkWell(
                onTap: () {
                  tapFeedback();
                  pickRide(context);
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                  child: Row(
                    children: [
                      RideIcon(
                        preset.id,
                        color: AppTheme.accentOf(context),
                        height: 34,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              preset.sign,
                              style: text.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              preset.rateLine(
                                base: meter.baseFare,
                                gasPrice: meter.gasPricePerLiter,
                                kmPerLiter: meter.kmPerLiter,
                              ),
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      chevron,
                    ],
                  ),
                ),
              ),
            ],
          ),
          Group(
            title: 'Fares',
            children: [
              NumberRow(
                label: preset.includedKm > 0 ? 'Minimum fare' : 'Starting fare',
                note: changed ? 'Usually ${rate(preset.flagdown)}' : null,
                prefix: '₱',
                value: meter.baseFare,
                allowZero: true,
                onChanged: (v) => meter.baseFare = v,
                below: changed
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: () => meter.baseFare = preset.flagdown,
                          child: Text('Go back to ${rate(preset.flagdown)}'),
                        ),
                      )
                    : null,
              ),
              NumberRow(
                label: 'Gas price',
                note: 'For your own car and gas estimates',
                prefix: '₱',
                suffix: '/L',
                value: meter.gasPricePerLiter,
                onChanged: (v) => meter.gasPricePerLiter = v,
              ),
              NumberRow(
                label: 'Fuel economy',
                suffix: 'km/L',
                value: meter.kmPerLiter,
                onChanged: (v) => meter.kmPerLiter = v,
              ),
              SwitchRow(
                label: 'Senior, PWD or student',
                note: 'Takes 20% off every fare',
                value: matrix.discountEnabled,
                onChanged: (v) {
                  matrix.setDiscountEnabled(v);
                  meter.applyFareMatrix(matrix);
                },
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 26, 4, 10),
            child: Text('Display', style: text.titleLarge),
          ),
          Segments<ThemeMode>(
            onPage: true,
            options: const {
              ThemeMode.system: 'Same as phone',
              ThemeMode.light: 'Day',
              ThemeMode.dark: 'Night',
            },
            value: theme.mode,
            onChanged: theme.setMode,
          ),
          Group(
            title: 'On this phone',
            children: [
              SwitchRow(
                label: 'Save battery',
                note: 'Checks GPS less often when you’re stopped',
                value: meter.batterySaver,
                onChanged: meter.setBatterySaver,
              ),
              if (!kIsWeb)
                SwitchRow(
                  label: 'Keep maps you’ve seen',
                  note: 'Loads them faster and without signal',
                  value: cache.enabled,
                  onChanged: cache.setEnabled,
                ),
            ],
          ),
          Group(
            title: 'About',
            indent: ActionRow.indent,
            children: [
              ActionRow(
                icon: CupertinoIcons.hand_raised,
                label: 'Privacy',
                note: 'Your trips stay on this phone',
                trailing: chevron,
                onTap: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) => const PrivacyScreen(),
                  ),
                ),
              ),
              ActionRow(
                icon: CupertinoIcons.doc_plaintext,
                label: 'Open-source licenses',
                trailing: chevron,
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: AppInfo.name,
                  applicationVersion: AppInfo.version,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: RatesNotice(),
          ),
          const SizedBox(height: 30),
          Center(
            child: BrandMark(height: 42, onNavy: AppTheme.isDark(context)),
          ),
          const SizedBox(height: 10),
          Text(
            'Version ${AppInfo.version}',
            textAlign: TextAlign.center,
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}
