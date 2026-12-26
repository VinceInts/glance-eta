import ActivityKit
import CoreLocation
import GlanceCore
import SwiftUI
import WidgetKit

/// Runs one trip: watches location, asks for a fresh ETA every couple of
/// minutes, and pushes it to the Live Activity.
///
/// iOS normally suspends an app soon after you leave it. Background location,
/// started while the app is open, keeps this one running until the trip ends.
@MainActor
final class TripSession: NSObject, ObservableObject {
    @Published private(set) var plan: TripPlan?
    @Published private(set) var estimate: TravelEstimate?
    @Published private(set) var trendMinutes = 0
    @Published private(set) var message: String?
    @Published private(set) var locationDenied = false

    private let refreshInterval: TimeInterval = 120
    private let maxDuration: TimeInterval = 3 * 3600
    private let arrivalRadius: CLLocationDistance = 150

    private let store = SharedStore()
    private let manager = CLLocationManager()
    private var activity: Activity<TripActivityAttributes>?
    private var samples: [TravelEstimate] = []
    private var origin: CLLocation?
    private var startedAt = Date.distantPast
    private var lastAttempt = Date.distantPast
    private var ticker: Task<Void, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.pausesLocationUpdatesAutomatically = false
        // Left over if the app was force-quit mid-trip; nothing would update them.
        for old in Activity<TripActivityAttributes>.activities {
            Task { await old.end(nil, dismissalPolicy: .immediate) }
        }
    }

    var leaveBy: Date? {
        estimate.flatMap { plan?.leaveBy(travelTime: $0.travelTime) }
    }

    func start(_ newPlan: TripPlan) {
        stop()
        plan = newPlan
        startedAt = .now
        message = nil
        store.plan = newPlan
        store.lastEstimate = nil
        store.remember(newPlan.destination)
        WidgetCenter.shared.reloadAllTimelines()

        manager.requestWhenInUseAuthorization()
        beginUpdatesIfAllowed()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshIfDue()
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    func stop() {
        ticker?.cancel()
        ticker = nil
        manager.stopUpdatingLocation()
        if let activity {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        activity = nil
        plan = nil
        estimate = nil
        origin = nil
        samples = []
        trendMinutes = 0
        lastAttempt = .distantPast
    }

    func refreshNow() {
        lastAttempt = .distantPast
        Task { await refreshIfDue() }
    }

    private func beginUpdatesIfAllowed() {
        guard plan != nil else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            locationDenied = false
            manager.allowsBackgroundLocationUpdates = true
            manager.showsBackgroundLocationIndicator = true
            manager.startUpdatingLocation()
        case .denied, .restricted:
            locationDenied = true
        default:
            break
        }
    }

    private func refreshIfDue() async {
        guard let plan, let origin else { return }
        let now = Date.now
        if now.timeIntervalSince(startedAt) > maxDuration {
            finish("Trip ended after 3 hours.")
            return
        }
        if origin.distance(from: plan.destination.coordinate.clLocation) < arrivalRadius {
            finish("You've arrived at \(plan.destination.name).")
            return
        }
        guard now.timeIntervalSince(lastAttempt) >= refreshInterval else { return }
        lastAttempt = now

        do {
            let result = try await ETAService.estimate(from: Coordinate(origin), to: plan.destination.coordinate)
            // The trip may have been stopped or replaced while waiting.
            guard self.plan == plan else { return }
            samples = samples.filter { now.timeIntervalSince($0.date) <= 1800 } + [result]
            estimate = result
            trendMinutes = TripMath.trendMinutes(samples)
            message = nil
            store.lastEstimate = result
            store.lastOrigin = Coordinate(origin)
            await publish(result, for: plan)
        } catch {
            guard self.plan == plan else { return }
            message = "Couldn't get traffic. Trying again shortly."
        }
    }

    private func publish(_ result: TravelEstimate, for plan: TripPlan) async {
        let state = TripActivityAttributes.ContentState(
            estimate: result,
            leaveBy: plan.leaveBy(travelTime: result.travelTime),
            trendMinutes: trendMinutes
        )
        let content = ActivityContent(state: state, staleDate: result.date.addingTimeInterval(refreshInterval * 3))
        if let activity {
            await activity.update(content)
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            activity = try? Activity.request(
                attributes: TripActivityAttributes(destinationName: plan.destination.name),
                content: content
            )
        } else {
            message = "Turn on Live Activities for GlanceETA in Settings to see this on your Lock Screen."
        }
    }

    private func finish(_ text: String) {
        stop()
        message = text
    }
}

extension TripSession: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.beginUpdatesIfAllowed() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            guard self.plan != nil else { return }
            self.origin = latest
            await self.refreshIfDue()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Usually temporary; Core Location keeps trying on its own.
    }
}
