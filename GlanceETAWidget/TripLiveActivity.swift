import ActivityKit
import GlanceCore
import SwiftUI
import WidgetKit

struct TripLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripActivityAttributes.self) { context in
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.attributes.destinationName).font(.headline).lineLimit(1)
                    Text(TripMath.durationText(context.state.estimate.travelTime))
                        .font(.system(.largeTitle, design: .rounded).bold())
                    StatusLine(state: context.state, isStale: context.isStale)
                }
                Spacer()
                LeaveCountdown(state: context.state)
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(TripMath.durationText(context.state.estimate.travelTime))
                        .font(.system(.title2, design: .rounded).bold())
                }
                DynamicIslandExpandedRegion(.trailing) {
                    LeaveCountdown(state: context.state)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.attributes.destinationName).lineLimit(1)
                        Spacer()
                        StatusLine(state: context.state, isStale: context.isStale)
                    }
                    .font(.caption)
                }
            } compactLeading: {
                Image(systemName: "car.fill")
            } compactTrailing: {
                Text(TripMath.durationText(context.state.estimate.travelTime))
            } minimal: {
                Text("\(Int((context.state.estimate.travelTime / 60).rounded(.up)))")
            }
        }
    }
}

private struct StatusLine: View {
    let state: TripActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        Group {
            if isStale {
                Text("Last updated \(state.estimate.date, style: .time)")
            } else {
                Text(TripMath.trendText(state.trendMinutes))
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

/// Counts down to the leave-by time, or shows the arrival time if there's no deadline.
private struct LeaveCountdown: View {
    let state: TripActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            if let leaveBy = state.leaveBy {
                if leaveBy > state.estimate.date {
                    Text("Leave in").font(.caption).foregroundStyle(.secondary)
                    // The system ticks this on its own between updates.
                    Text(timerInterval: state.estimate.date...leaveBy, countsDown: true)
                        .font(.title2.bold().monospacedDigit())
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 100, alignment: .trailing)
                } else {
                    Text("Leave now").font(.title3.bold())
                }
            } else {
                Text("Arrive").font(.caption).foregroundStyle(.secondary)
                Text(state.estimate.arrival, style: .time).font(.title3.bold())
            }
        }
    }
}
