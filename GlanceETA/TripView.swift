import GlanceCore
import SwiftUI

struct TripView: View {
    @EnvironmentObject private var session: TripSession
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            if session.locationDenied {
                ContentUnavailableView {
                    Label("Location is off", systemImage: "location.slash")
                } description: {
                    Text("GlanceETA needs your location to work out the drive.")
                } actions: {
                    Button("Open Settings") {
                        openURL(URL(string: UIApplication.openSettingsURLString)!)
                    }
                }
            } else if let estimate = session.estimate {
                details(estimate)
            } else {
                ProgressView("Checking traffic…")
            }
            if let message = session.message {
                Text(message).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            Spacer()
            Button(role: .destructive) {
                session.stop()
            } label: {
                Text("End trip").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .padding()
        .navigationTitle(session.plan?.destination.name ?? "")
        .toolbar {
            Button("Refresh", systemImage: "arrow.clockwise") { session.refreshNow() }
        }
    }

    private func details(_ estimate: TravelEstimate) -> some View {
        VStack(spacing: 12) {
            Text(TripMath.durationText(estimate.travelTime))
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text("Leave now, arrive \(estimate.arrival, style: .time)")
                .font(.title3)
            Text("\(TripMath.trendText(session.trendMinutes)) · Updated \(estimate.date, style: .time)")
                .foregroundStyle(.secondary)
            if let leaveBy = session.leaveBy {
                Group {
                    if leaveBy > .now {
                        Text("Leave by \(leaveBy, style: .time)")
                    } else {
                        Text("Leave now")
                    }
                }
                .font(.title2.bold())
                .padding(.top, 12)
            }
        }
    }
}
