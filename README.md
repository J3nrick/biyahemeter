# Biyahe Meter

Fare estimator and bill splitter for rides in the Philippines. It measures your
trip by GPS, works out the fare as you go, and divides it between friends.

- **Live fare** for taxi, TNVS, jeepney, tricycle, or your own car's fuel cost
- **Barkada mode**: pick how many are riding and see each person's share live
- **Split the fare** after the trip: equally, by drop-off point, or custom;
  with toll/parking/tip, 20% discounts per person, and a message for the group chat
- Works with the screen off (Android notification, iOS Live Activity)
- No account, no server. Trips stay on the phone

Fares are estimates based on LTFRB rates. Biyahe Meter is not affiliated with
the LTFRB and is not a substitute for a sealed taximeter.

## Run it

Flutter 3.38.7 (the version CI and Vercel use).

```bash
flutter pub get
flutter run            # phone or emulator
flutter run -d chrome  # web
flutter analyze && flutter test
```

## Where things are

| Path | What |
|---|---|
| `lib/core/models/fare_preset.dart` | **Fare rates.** Update these when the LTFRB does, and bump `ratesVersion` |
| `lib/features/meter/` | GPS metering, home screen, trip summary |
| `lib/features/split/` | Bill splitting: maths (`fare_split.dart`), saved group, screen |
| `lib/features/onboarding/premium_splash_view.dart` | Splash animation |
| `lib/core/brand/logo_paths.dart` | The logo as vector paths |

## Release

Web: every push to `main` deploys to Vercel (`vercel.json`).
Android and iOS: see [docs/RELEASE.md](docs/RELEASE.md).
