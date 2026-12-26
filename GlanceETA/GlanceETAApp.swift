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
        }
    }
}
