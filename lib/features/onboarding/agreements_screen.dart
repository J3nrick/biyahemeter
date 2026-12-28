import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:biyahe_meter/core/brand/brand_mark.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';
import 'package:biyahe_meter/core/widgets/navy_panel.dart';
import 'package:biyahe_meter/features/fare/ride_picker.dart';
import 'package:biyahe_meter/features/meter/home_screen.dart';
import 'package:biyahe_meter/features/onboarding/agreements_provider.dart';
import 'package:biyahe_meter/features/settings/privacy_screen.dart';

/// First run: what the app is and isn't, agreed to in one tap, then which ride
/// you're taking.
class AgreementsScreen extends StatelessWidget {
  const AgreementsScreen({super.key});

  static const _points = [
    (
      'It’s an estimate',
      'The fare comes from distance and waiting time, so it can differ from '
          'what you’re charged. Biyahe Meter is not a substitute for a sealed, '
          'LTFRB-approved taximeter.',
    ),
    (
      'It needs your location',
      'That’s how it measures the ride, also with the phone locked while a '
          'trip runs. Trips are saved only on this phone and are never sent to '
          'us.',
    ),
    (
      'Eyes on the road',
      'If you’re driving, start the trip before you move and leave the phone '
          'alone until you stop.',
    ),
  ];

  void _agree(BuildContext context) {
    HapticFeedback.mediumImpact().ignore();
    context.read<AgreementsProvider>().acceptAll();
    Navigator.of(context).pushReplacement(
      CupertinoPageRoute<void>(builder: (_) => const _FirstRide()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 640 ? (width - 480) / 2 : 24.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppTheme.navy,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppTheme.navy,
        body: NavyPanel(
          radius: 0,
          padding: EdgeInsets.zero,
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(side, 40, side, 16),
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: BrandMark(height: 58, onNavy: true),
                      ),
                      const SizedBox(height: 44),
                      Text(
                        'Before you ride',
                        style: text.headlineMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 22),
                      for (final (i, (title, body)) in _points.indexed) ...[
                        if (i > 0)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 18),
                            child: Divider(color: NavyPanel.rule),
                          ),
                        Text(
                          title,
                          style: text.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          body,
                          style: text.bodyMedium?.copyWith(
                            color: NavyPanel.soft,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(side, 8, side, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SolidButton(
                        label: 'I understand',
                        fill: Colors.white,
                        on: AppTheme.navy,
                        onPressed: () => _agree(context),
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) => const PrivacyScreen(),
                          ),
                        ),
                        child: const Text('Read about privacy'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The list of rides, once, so the first fare is for the right ride.
class _FirstRide extends StatelessWidget {
  const _FirstRide();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: RideList(
        onPicked: () => Navigator.of(context).pushReplacement(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => const HomeScreen(),
            transitionsBuilder: (_, a, _, child) =>
                FadeTransition(opacity: a, child: child),
            transitionDuration: AppTheme.motion(
              context,
              const Duration(milliseconds: 320),
            ),
          ),
        ),
      ),
    ),
  );
}
