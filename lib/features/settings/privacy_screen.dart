import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:biyahe_meter/core/app_info.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';
import 'package:biyahe_meter/core/widgets/controls.dart';

/// The privacy policy in short, readable without a signal. The full text is
/// docs/PRIVACY_POLICY.md, hosted at [AppInfo.privacyUrl]; keep them in step.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _parts = [
    (
      'Where you are',
      'Your location is used to show you on the map and to measure how far you '
          'ride. During a trip it keeps measuring while the phone is locked or '
          'you’re in another app, and it stops when you stop the trip. It is '
          'never sent to us.',
    ),
    (
      'What is kept',
      'Your trips, your settings, and the names and payment number you type '
          'when you split a fare are saved on this phone. We have no accounts '
          'and no servers, so we can’t see them. Deleting the app deletes '
          'them.',
    ),
    (
      'What goes online',
      'The map comes from OpenStreetMap. Like any website, it sees your '
          'internet address and which part of the map you’re looking at. It '
          'doesn’t get your GPS location or your trips.',
    ),
    (
      'What you share',
      'Sharing a trip card, a split or your trip opens your phone’s share menu. '
          'Nothing is sent until you pick an app and a person.',
    ),
    (
      'What we don’t do',
      'No ads, no analytics, no tracking, and nothing is sold.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 640 ? (width - 600) / 2 : 16.0;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          side,
          8,
          side,
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          Group(
            children: [
              for (final (title, body) in _parts)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: text.bodyMedium?.copyWith(
                          color: AppTheme.mutedOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            child: TextButton.icon(
              icon: const Icon(CupertinoIcons.arrow_up_right_square, size: 18),
              label: const Text('Read the full privacy policy'),
              onPressed: () => launchUrl(
                Uri.parse(AppInfo.privacyUrl),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
