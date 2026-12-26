import XCTest
@testable import GlanceCore

final class GlanceCoreTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let gym = Destination(name: "Gym", address: "1 Main St", coordinate: .init(latitude: 1, longitude: 2))

    private func sample(_ minutesAgo: Double, _ driveMinutes: Double) -> TravelEstimate {
        TravelEstimate(date: now.addingTimeInterval(-minutesAgo * 60), travelTime: driveMinutes * 60)
    }

    func testLeaveBySubtractsDriveAndBuffer() {
        let plan = TripPlan(destination: gym, arriveBy: now.addingTimeInterval(3600), buffer: 300)
        XCTAssertEqual(plan.leaveBy(travelTime: 1800), now.addingTimeInterval(1500))
        XCTAssertNil(TripPlan(destination: gym).leaveBy(travelTime: 1800))
    }

    func testTrendUsesOnlyRecentSamples() {
        XCTAssertEqual(TripMath.trendMinutes([]), 0)
        XCTAssertEqual(TripMath.trendMinutes([sample(0, 30)]), 0)
        XCTAssertEqual(TripMath.trendMinutes([sample(30, 10), sample(8, 26), sample(0, 32)]), 6)
        XCTAssertEqual(TripMath.trendMinutes([sample(8, 32), sample(0, 28)]), -4)
    }

    func testNextOccurrenceRollsToTomorrow() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        func at(_ day: Int, _ hour: Int) -> Date {
            calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour))!
        }
        XCTAssertEqual(TripMath.nextOccurrence(of: at(1, 7), after: at(1, 23), calendar: calendar), at(2, 7))
        XCTAssertEqual(TripMath.nextOccurrence(of: at(1, 9), after: at(1, 8), calendar: calendar), at(1, 9))
    }

    func testText() {
        XCTAssertEqual(TripMath.durationText(31.2 * 60), "32 min")
        XCTAssertEqual(TripMath.durationText(3600), "1 hr")
        XCTAssertEqual(TripMath.durationText(65 * 60), "1 hr 5 min")
        XCTAssertEqual(TripMath.trendText(6), "Up 6 min")
        XCTAssertEqual(TripMath.trendText(-4), "Down 4 min")
    }

    func testStoreRoundTripAndPlaceOrder() throws {
        let suite = "GlanceCoreTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let store = SharedStore(defaults: defaults)
        let work = Destination(name: "Work", address: "", coordinate: .init(latitude: 3, longitude: 4))

        store.remember(gym)
        store.remember(work)
        store.remember(gym)
        XCTAssertEqual(store.places, [gym, work])

        store.plan = TripPlan(destination: gym, arriveBy: now, buffer: 60)
        XCTAssertEqual(store.plan?.arriveBy, now)
        store.plan = nil
        XCTAssertNil(store.plan)
    }
}
