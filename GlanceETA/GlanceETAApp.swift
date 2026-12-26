import GlanceCore
import SwiftUI

@main
struct GlanceETAApp: App {
    @StateObject private var session = TripSession()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                if session.plan == nil {
                    PlacesView()
                } else {
                    TripView()
                }
            }
            .environmentObject(session)
            #if DEBUG
            .task { startDemoTripIfAsked() }
            #endif
        }
    }

    #if DEBUG
    /// Lets CI exercise a real trip: launch with `-demoTrip YES`.
    private func startDemoTripIfAsked() {
        guard UserDefaults.standard.bool(forKey: "demoTrip") else { return }
        session.start(TripPlan(
            destination: Destination(
                name: "San Jose Airport",
                address: "",
                coordinate: Coordinate(latitude: 37.3639, longitude: -121.9289)
            ),
            arriveBy: .now.addingTimeInterval(2 * 3600),
            buffer: 300
        ))
    }
    #endif
}
