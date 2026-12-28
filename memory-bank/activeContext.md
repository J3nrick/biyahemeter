# Active Context

## Current state (28 Dec 2026, v2.0.0+3, branch `redesign-v2`)
New visual identity and App Store preparation, on top of the v1.1.0 fare and
splitting work. `flutter analyze` clean, all tests pass, web release build used
at iPhone sizes in light and dark with a simulated trip. Not yet tested on a
real phone. Store steps: `docs/APP_STORE.md`, `docs/RELEASE.md`.

## Look: a conductor's ticket
- Two inks per screen. `Stock` is the paper (one per kind of ride: taxi yellow,
  TNVS pink, jeepney orange, modern jeepney mint, tricycle blue, own car
  white); `Print.bottle` is the only ink. At night `Print.of` swaps them.
- `PunchedTicket` cuts a real hole through the ticket for every kilometre, so
  the map shows through. The line under the marks is what the minimum fare
  covers.
- Everything that isn't a ticket is a printed form: plain page, ruled rows
  (`core/widgets/controls.dart`), square corners. No cards, shadows, gradients
  or blur. This replaces the older frosted-glass direction.
- Red (`AppTheme.stamp`) is only for Stop and for things that can't be undone.
- Type: Saira for the interface, Saira Stencil One for fares and ride names (the
  logo's own style). Both bundled in `assets/fonts`.
- `TripCard` is the shared picture and always uses day colours.
- `snapSizes` on the home sheet must stay the same list between builds, or the
  sheet snaps back on every GPS update.

## Splash: "The road is the meter" (`premium_splash_view.dart`)
A headlight lays down the logo's road, BIYAHE rises from it letter by letter,
METER rolls digits into letters, then `SplashIris` (used in `main.dart`) opens
the app with a GPS ping from where the map's location dot sits. Yellow on
bottle green, the same green as the native launch screens.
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
