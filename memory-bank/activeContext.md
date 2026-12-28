# Active Context

## Current state (22 Dec 2026, v1.1.0+2)
Pre-deploy pass: LTFRB rates of 28 Sept 2026, barkada mode and fare splitting,
new splash, and metering fixes. `flutter analyze` clean, all tests pass, web
release build checked in a browser. Not yet tested on a real phone.

## Splash: "The road is the meter" (`premium_splash_view.dart`)
A headlight lays down the logo's road, BIYAHE rises from it letter by letter,
METER rolls digits into letters, then `SplashIris` (used in `main.dart`) opens
the app with a GPS ping from where the map's location dot sits.
- Hand-off at ~1.56 s on first launch, x0.62 on repeat launches. Tap skips.
- The next screen is built at `restMs`, behind the still logo. Keep it that way:
  building it during the animation or the iris drops frames.
- One `CustomPainter`, vector fills from `logo_paths.dart`, gradients for glow.
  Don't add ShaderMask, Opacity, BackdropFilter, MaskFilter.blur or saveLayer.

## Splitting (`lib/features/split/`)
- `SplitCalculator` works in whole centavos; shares always add up to the bill.
- The 20% discount comes off that person's share of the fare, not the extras.
  If the whole fare was already discounted, it isn't applied twice.
- Jeepney presets are `perPassenger`: the bill is fare x riders.
- A split is saved inside its `TripRecord`; the group and GCash number live in
  the `app_state` box (`BarkadaProvider`).

## Metering rules worth keeping
- One `tripId` per trip: stop, resume, stop updates one history entry.
- GPS wobble while parked is ignored; jumps over 500 m count only if drivable.
- If the device reports no speed, it's derived, so moving isn't billed as waiting.
- A custom base fare survives restarts until `FarePreset.ratesVersion` changes.
