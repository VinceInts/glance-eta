import AppIntents
import CoreLocation
import GlanceCore
import SwiftUI
import WidgetKit

/// Tapping refresh runs this. The system reloads the widget afterwards, and
/// the reload is what fetches the new ETA.
struct RefreshETAIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh ETA"
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult { .result() }
}

struct ETAEntry: TimelineEntry {
    let date: Date
    var plan: TripPlan?
    var estimate: TravelEstimate?

    /// Yesterday's deadline is no use today.
    var leaveBy: Date? {
        guard let plan, let estimate, let arriveBy = plan.arriveBy, arriveBy > date else { return nil }
        return plan.leaveBy(travelTime: estimate.travelTime)
    }
}

struct ETAProvider: TimelineProvider {
    private static let sample = ETAEntry(
        date: .now,
        plan: TripPlan(destination: Destination(
            name: "Work", address: "", coordinate: Coordinate(latitude: 0, longitude: 0)
        )),
        estimate: TravelEstimate(date: .now, travelTime: 32 * 60)
    )

    func placeholder(in context: Context) -> ETAEntry { Self.sample }

    func getSnapshot(in context: Context, completion: @escaping (ETAEntry) -> Void) {
        let store = SharedStore()
        guard !context.isPreview, let plan = store.plan else {
            completion(Self.sample)
            return
        }
        completion(ETAEntry(date: .now, plan: plan, estimate: store.lastEstimate))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ETAEntry>) -> Void) {
        let manager = CLLocationManager()
        let current = manager.isAuthorizedForWidgetUpdates ? manager.location : nil
        Task {
            let store = SharedStore()
            var estimate = store.lastEstimate
            if let plan = store.plan, let origin = current.map(Coordinate.init) ?? store.lastOrigin,
               let fresh = try? await ETAService.estimate(from: origin, to: plan.destination.coordinate) {
                estimate = fresh
                store.lastEstimate = fresh
            }
            let entry = ETAEntry(date: .now, plan: store.plan, estimate: estimate)
            completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(15 * 60))))
        }
    }
}

struct ETAWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ETAEntry

    var body: some View {
        if let plan = entry.plan {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(plan.destination.name).font(.headline).lineLimit(1)
                    Spacer(minLength: 0)
                    if family == .systemSmall {
                        Button(intent: RefreshETAIntent()) {
                            Image(systemName: "arrow.clockwise")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Refresh ETA")
                    }
                }
                if family == .systemSmall { Spacer(minLength: 0) }
                if let estimate = entry.estimate {
                    Text(TripMath.durationText(estimate.travelTime))
                        .font(family == .systemSmall ? .system(.title, design: .rounded).bold() : .body.bold())
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    if let leaveBy = entry.leaveBy {
                        Text("Leave by \(leaveBy, style: .time)").font(.caption.bold())
                    }
                    if family == .systemSmall {
                        Text("As of \(estimate.date, style: .time)").font(.caption2).foregroundStyle(.secondary)
                    }
                } else {
                    Text("No ETA yet").font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text("Open GlanceETA to pick a destination").font(.caption)
        }
    }
}

struct ETAWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ETAWidget", provider: ETAProvider()) { entry in
            ETAWidgetView(entry: entry).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Drive time")
        .description("Traffic to your latest destination. Tap refresh for a new reading.")
        .supportedFamilies([.systemSmall, .accessoryRectangular])
    }
}
