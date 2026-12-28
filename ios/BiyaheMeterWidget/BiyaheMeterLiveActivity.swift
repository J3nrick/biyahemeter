import ActivityKit
import SwiftUI
import WidgetKit

// Must match live_activities' own struct EXACTLY (name and fields), or the
// activity is created but never shown.
struct LiveActivitiesAppAttributes: ActivityAttributes, Identifiable {
  public typealias LiveDeliveryData = ContentState

  public struct ContentState: Codable, Hashable {
    var appGroupId: String
  }

  var id = UUID()
}

extension LiveActivitiesAppAttributes {
  func prefixedKey(_ key: String) -> String { "\(id)_\(key)" }
}

// Same value as TripLiveService.appGroupId in lib/services/trip_live_service.dart.
private let sharedDefaults = UserDefaults(suiteName: "group.ph.biyahemeter.app")

// The app's fare panel: navy with the logo's cyan (lib/core/theme/app_theme.dart).
private let navy = Color(red: 0x0A / 255, green: 0x1A / 255, blue: 0x3D / 255)
private let roadCyan = Color(red: 0x41 / 255, green: 0xD1 / 255, blue: 0xFF / 255)

/// Values written by TripLiveService (keys: fare, distance, elapsed, waiting, preset).
private struct Trip {
  let fare, distance, elapsed, waiting, preset: String

  init(_ attributes: LiveActivitiesAppAttributes) {
    func value(_ key: String) -> String {
      sharedDefaults?.string(forKey: attributes.prefixedKey(key)) ?? ""
    }
    fare = value("fare")
    distance = value("distance")
    elapsed = value("elapsed")
    waiting = value("waiting")
    preset = value("preset")
  }

  var details: String {
    [distance, elapsed, waiting].filter { !$0.isEmpty }.joined(separator: ", ")
  }

  /// "₱123.45" read aloud as "123.45 pesos".
  var spokenFare: String {
    fare.replacingOccurrences(of: "₱", with: "") + " pesos"
  }
}

struct BiyaheMeterLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: LiveActivitiesAppAttributes.self) { context in
      LockScreenTripView(trip: Trip(context.attributes))
        .activityBackgroundTint(navy)
        .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      let trip = Trip(context.attributes)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Label(trip.preset, systemImage: "car.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(roadCyan)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(trip.fare)
            .font(.title3.weight(.bold).monospacedDigit())
            .accessibilityLabel("Fare \(trip.spokenFare)")
        }
        DynamicIslandExpandedRegion(.bottom) {
          Text(trip.details)
            .font(.footnote.monospacedDigit())
            .foregroundStyle(.secondary)
        }
      } compactLeading: {
        Image(systemName: "car.fill")
          .foregroundStyle(roadCyan)
          .accessibilityHidden(true)
      } compactTrailing: {
        Text(trip.fare)
          .font(.caption.weight(.bold).monospacedDigit())
          .accessibilityLabel("Fare \(trip.spokenFare)")
      } minimal: {
        Image(systemName: "car.fill")
          .foregroundStyle(roadCyan)
          .accessibilityLabel("Trip in progress")
      }
    }
  }
}

private struct LockScreenTripView: View {
  let trip: Trip

  var body: some View {
    HStack(alignment: .center, spacing: 14) {
      VStack(alignment: .leading, spacing: 2) {
        Label(trip.preset.isEmpty ? "Trip in progress" : trip.preset, systemImage: "car.fill")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(roadCyan)
        Text(trip.fare)
          .font(.system(size: 40, weight: .semibold).monospacedDigit())
          .minimumScaleFactor(0.6)
          .lineLimit(1)
          .accessibilityLabel("Fare \(trip.spokenFare)")
      }
      Spacer(minLength: 8)
      VStack(alignment: .trailing, spacing: 2) {
        ForEach([trip.distance, trip.elapsed, trip.waiting].filter { !$0.isEmpty }, id: \.self) {
          Text($0)
        }
      }
      .font(.subheadline.monospacedDigit())
      .foregroundStyle(.white.opacity(0.78))
    }
    .foregroundStyle(.white)
    .padding(16)
  }
}
