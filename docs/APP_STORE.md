# App Store listing

Everything to paste into App Store Connect. Signing and uploading are in
[RELEASE.md](RELEASE.md).

## App information

| Field | Text | Limit |
|---|---|---|
| Name | `Biyahe Meter: Fare Estimator` | 28 / 30 |
| Subtitle | `Taxi, jeep at hatian ng pasahe` | 30 / 30 |
| Primary category | Travel | |
| Secondary category | Navigation | |
| Primary language | English (U.S.) | |
| Copyright | `2026 [DEVELOPER NAME]` | |
| Privacy Policy URL | `https://biyahemeter.vercel.app/privacy.html` | |
| Support URL | `https://biyahemeter.vercel.app/support.html` | |
| Marketing URL | `https://biyahemeter.vercel.app` | |

If the name is taken, try `Biyahe Meter PH`. Keep "estimator" in the subtitle
then: the app must never read as a replacement for a taximeter.

**Keywords** (96 / 100):

```
pasahe,tnvs,jeepney,tricycle,calculator,commute,split,bill,barkada,trapik,philippines,manila,gas
```

**Promotional text** (can be changed any time):

> See what the ride should cost before you pay, then split it with the barkada.
> Taxi, TNVS, jeepney, tricycle, or your own car.

## Description

> Know what the ride should cost before you pay.
>
> Pick your ride, tap Start trip, and Biyahe Meter follows the road with you.
> The fare builds up from the distance you travel and the time you spend stuck
> in traffic, and every kilometer punches a hole in your ticket.
>
> EVERY KIND OF RIDE
> Taxi, TNVS sedan, hatchback and SUV, traditional and modern jeepney, and
> tricycle, each with its own rates. Driving your own car? Type in today's gas
> price and your km per liter to see what the trip costs in gas.
>
> SPLIT IT WITH THE BARKADA
> Two to twelve people. Split equally, by who got off where, or type each
> amount. Add tolls and tips, take 20% off for a senior, PWD or student, round
> up to whole pesos, and send the list to the group chat with your GCash or Maya
> number.
>
> KEEPS COUNTING WITH THE PHONE LOCKED
> The fare stays on your Lock Screen and in the Dynamic Island while a trip
> runs.
>
> YOUR TRIPS STAY ON YOUR PHONE
> No account, no ads, no tracking. Past trips are saved only on your phone, and
> you can share one as a picture, a PDF or a message.
>
> PLEASE NOTE
> Biyahe Meter gives estimates. It is not a substitute for a sealed,
> LTFRB-approved taximeter, and it does not include surge pricing or pick-up
> fees. Rates are based on fares publicly announced by the LTFRB
> (https://ltfrb.gov.ph). Biyahe Meter is not affiliated with or endorsed by the
> LTFRB. Using GPS in the background can use more battery.

## What's New (version 2.0.0)

First App Store release, so App Store Connect doesn't ask for this. For later
versions, one or two plain sentences are enough.

## App Privacy

- **Data Not Collected.** Location is used on the phone only. Map tiles are
  fetched from OpenStreetMap to draw the map; no location, trip or identifier
  is sent with them.

## Age rating

Answer **No / None** to every question: no user-generated content, no web
access, no ads, no gambling, no medical content. That gives the lowest rating.

## App Review information

- Sign-in required: **No**
- Contact: your name, phone and email
- Notes (paste):

> Biyahe Meter estimates fares for rides in the Philippines.
>
> To try it: tap "I understand", choose Taxi, tap "Start trip" and allow
> location. With Simulator > Features > Location > City Run or Freeway Drive,
> the fare and distance start to move within seconds. Tap "Stop trip" to see
> the ticket, split it, or share it.
>
> Background location (UIBackgroundModes: location) is used only during a trip
> the user has started, to keep measuring distance while the phone is locked.
> The system location indicator is shown and a Live Activity shows the running
> fare. Tracking ends when the user taps "Stop trip".
>
> Fares are estimates based on rates publicly announced by the Land
> Transportation Franchising and Regulatory Board (https://ltfrb.gov.ph). The
> app is not affiliated with the LTFRB and says so on first launch, when
> choosing a ride, and in Settings. No account is needed and no data is
> collected.

## Pricing and availability

Free. Availability: Philippines at least; the rates only make sense there.

## Screenshots

[app-store-screenshots/](app-store-screenshots/), in order, 1320 x 2868 (6.9-inch
iPhone). App Store Connect scales these down for every other iPhone, and the app
is iPhone-only, so no iPad set is needed.

They show the real app at iPhone size with a simulated trip, taken from the web
build. If anything on screen changes, or a screen looks different on your
iPhone, replace them with captures from the TestFlight build.

## Before pressing Submit

- [ ] `[DATE]`, `[DEVELOPER NAME]` and `[CONTACT EMAIL]` filled in in
      `docs/PRIVACY_POLICY.md`, `web/privacy.html` and `web/support.html`, and
      both pages open at the URLs above
- [ ] Rates in `lib/core/models/fare_preset.dart` checked against
      [ltfrb.gov.ph](https://ltfrb.gov.ph), and `ratesAsOf` updated
- [ ] One real ride with the TestFlight build: phone locked for a few minutes,
      the Lock Screen fare moving, the distance close to Google Maps
- [ ] The same ride again after declining location, to see the message that
      explains it
