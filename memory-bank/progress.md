# Progress

## Working Features
- Antigravity agent harness infrastructure configured (.agentignore, Master Directive, Memory Bank).
- Apple Human Interface Guidelines (`apple-hig`) agent skill installed.
- Native Android Emulator environment configured (`Pixel_8_Pro` on API 34 ARM64).
- OpenJDK 21 installed and configured with Flutter toolchain.
- Splash Screen (`PremiumSplashView`) upgraded with critically damped spring physics and frosted glass badges.
- Permissions / Agreements Screen (`AgreementsScreen`) polished with HIG typography, 44x44pt touch targets, and frosted bottom action bar.
- Dashboard & Meter (`home_screen.dart`): converted status bar to frosted pill, enhanced fare hero with tabular figures, stripped muddy drop shadows.
- Shared Surfaces (`glass_card.dart`): elevated `GlassCard` and `MetricCard` with translucent system materials, hairline borders, and `FontFeature.tabularFigures()`.
- Trip Summary Sheet (`trip_summary_sheet.dart`): wrapped in native frosted glass with 20px blur and translucent surface.
- Driver Insights (`analytics_screen.dart`): refactored metric cards and trip list items to grouped translucent materials.
- Live mobile application execution and hot reload confirmed running on `iPhone_17_Pro` virtual device (1206x2622 px @ 460 ppi, 19.5:9 display ratio, hole cutout).
- Web release output compiled via `flutter build web --release` and pushed to `origin/main` for Vercel static serving.
- High-definition favicon and PWA icon suite (`favicon.png`, `Icon-192`, `Icon-512`, `Icon-maskable-*`) designed and generated with Apple-style rounded squircle gradient and subpixel-smoothed HD BiyaheMeter mark.
- Map renderer restored to high-performance `flutter_map` (7.0.2) + CartoDB dark/light raster tiles + OSM attribution + animated pulsing GPS radar puck + offline caching (`MapCacheService`), resolving black/blank map failure from `maplibre_gl`.
- Premium interactive button architecture implemented (`PremiumInteractiveButton` and dual-stage `Pressable`) featuring 95% depress micro-animations, physical shadow collapse, dual-stage tactile haptics (`lightImpact` on press, `selectionClick` on release), and responsive `ConstrainedBox` max-width bounds across mobile and tablet/desktop viewports.
- Comprehensive UI lag elimination across the app: throttled sheet drag rebuilds, isolated pulsing GPS puck and map canvas with `RepaintBoundary`, replaced costly multi-pass GPU `BackdropFilter` shaders with performant translucent system materials, and integrated tile caching.
- Upgraded Splash Screen (`SplashScreen` in `premium_splash_view.dart`) with the high-energy **Neon Transit Beam Reveal & Hyperspace Zoom**: animated horizontal laser transit streak across the road baseline with cascading speed dash ignition, upward scanning wavefront revealing stencil lettering, electric header pop, specular liquid sheen glint, and a dynamic 3.4x hyperspace forward zoom transition into the onboarding agreements flow.

- v1.1.0: fare rates effective 28 Sept 2026, `FarePreset.includedKm` and `perPassenger` for jeepneys, barkada mode, fare splitting, "road is the meter" splash with vector logo, bundled fonts, web PDF receipts, location-permission messages, remembered dark mode.
- v2.0.0: v1.1.0's navy, white and blue refined on every screen (bigger fare in Inter Display, `NavyPanel`, `RoadGauge`, toned map, drawn vehicle icons, grouped rows), ride picker, one-tap agreements then first ride, light/dark/automatic, past trips by day with delete, PDF in the same style, app icon redrawn as vectors (light, dark, tinted), Live Activity on navy.
- App Store: Runner privacy manifest, iPhone-only and portrait-only, Xcode 26 in CI, hosted privacy and help pages, listing text.
- Fixed: the fare sheet couldn't be pulled up while a trip was running; reopening a split lost the saved choices; map credit was hidden behind the sheet.

## Known Issues / Bugs
- Regular taxi flagdown (P65) was announced as provisional; recheck before each release.
- OSM's public tiles allow light use only; move to a keyed provider before heavy traffic.

## Pending Queue
- [ ] Connect trip meter and location tracking to live provider.
- [ ] Audit database schemas and backend APIs using MCP.
- [ ] Expand desktop split-view components with native Cupertino / macOS UI.


