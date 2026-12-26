#if os(iOS)
import ActivityKit
import Foundation

public struct TripActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var estimate: TravelEstimate
        public var leaveBy: Date?
        public var trendMinutes: Int

        public init(estimate: TravelEstimate, leaveBy: Date?, trendMinutes: Int) {
            self.estimate = estimate
            self.leaveBy = leaveBy
            self.trendMinutes = trendMinutes
        }
    }

    public var destinationName: String

    public init(destinationName: String) {
        self.destinationName = destinationName
    }
}
#endif
