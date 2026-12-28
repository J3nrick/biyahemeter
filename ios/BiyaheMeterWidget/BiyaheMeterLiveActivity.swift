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

// The app's ticket: bottle-green ink on the ride's paper (lib/core/theme/stock.dart).
private let bottle = Color(red: 0x0F / 255, green: 0x3D / 255, blue: 0x34 / 255)
private let taxiPaper = Color(red: 0xF6 / 255, green: 0xD8 / 255, blue: 0x60 / 255)

private extension Color {
  /// "F6D860" as sent by TripLiveService; the taxi's yellow if it's missing.
  init(paper hex: String) {
    guard hex.count == 6, let v = UInt32(hex, radix: 16) else {
      self = taxiPaper
      return
    }
    self.init(
      red: Double((v >> 16) & 0xFF) / 255,
      green: Double((v >> 8) & 0xFF) / 255,
      blue: Double(v & 0xFF) / 255
    )
  }
}

/// Values written by TripLiveService (keys: fare, distance, elapsed, waiting, preset, paper).
private struct Trip {
  let fare, distance, elapsed, waiting, preset: String
  let paper: Color

  init(_ attributes: LiveActivitiesAppAttributes) {
    func value(_ key: String) -> String {
      sharedDefaults?.string(forKey: attributes.prefixedKey(key)) ?? ""
    }
    fare = value("fare")
    distance = value("distance")
    elapsed = value("elapsed")
    waiting = value("waiting")
    preset = value("preset")
    paper = Color(paper: value("paper"))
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
      let trip = Trip(context.attributes)
      LockScreenTripView(trip: trip)
        .activityBackgroundTint(trip.paper)
        .activitySystemActionForegroundColor(bottle)
    } dynamicIsland: { context in
      let trip = Trip(context.attributes)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Label(trip.preset, systemImage: "car.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(trip.paper)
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
          .foregroundStyle(trip.paper)
          .accessibilityHidden(true)
      } compactTrailing: {
        Text(trip.fare)
          .font(.caption.weight(.bold).monospacedDigit())
          .accessibilityLabel("Fare \(trip.spokenFare)")
      } minimal: {
        Image(systemName: "car.fill")
          .foregroundStyle(trip.paper)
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
        Text(trip.preset.isEmpty ? "Trip in progress" : trip.preset)
          .font(.subheadline.weight(.semibold))
        Text(trip.fare)
          .font(.system(size: 40, weight: .heavy).monospacedDigit())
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
      .font(.subheadline.weight(.medium).monospacedDigit())
    }
    .foregroundStyle(bottle)
    .padding(16)
  }
}
