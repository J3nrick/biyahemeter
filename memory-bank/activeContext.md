# Active Context

## Current state (29 Dec 2026, v2.0.0+3, branch `redesign-v2`)
The v1.1.0 look (navy, white, blue, cyan) refined, plus App Store preparation.
`flutter analyze` clean, all tests pass, web release build used at iPhone sizes
in light and dark with a simulated trip. Not yet tested on a real phone. Store
steps: `docs/APP_STORE.md`, `docs/RELEASE.md`.

The owner rejected a coloured "conductor's ticket" redesign: keep the logo's
colours. "More premium" means better finish, not a new identity.

## Look: the logo's navy, white and blue (`core/theme/app_theme.dart`)
- Light, quiet screens (F5F6F8 page, white cards; 0E1014 / 181B22 at night) with
  one rich surface, `NavyPanel`, for the number that matters: the fare, the
  trip card, the split, a period's total. One per screen.
- Cyan is the road: the route on the map and `RoadGauge`, which fills with every
  kilometre and starts over. Blue is for the main button and selected things.
  Red is only for Stop and for what can't be undone.
- Type: Inter, with its display cut (`Inter Display`, optical size 32) for
  amounts and titles, set tight. Pesos big, sign and centavos quieter
  (`RollingFare`). Sentence case everywhere.
- Rows live in a `Group` (one card, hairlines between). Pass `onCard: true`
  inside a white sheet, where groups are tinted instead.
- `RideIcon` draws each vehicle from paths, so a jeepney looks like one.
- Map tiles are OSM's, toned on the phone by `_MapTone` (one colour matrix over
  the whole layer; per-tile filters show seams).
- `TripCard` is the shared picture and looks the same day and night.
- `snapSizes` on the home sheet must stay the same list between builds, or the
  sheet snaps back on every GPS update.

## Splash: "The road is the meter" (`premium_splash_view.dart`)
A headlight lays down the logo's road, BIYAHE rises from it letter by letter,
METER rolls digits into letters, then `SplashIris` (used in `main.dart`) opens
the app with a GPS ping from where the map's location dot sits. White and cyan
on navy 060D20, the same navy as the native launch screens.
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
