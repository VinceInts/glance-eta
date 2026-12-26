import Foundation

public struct Coordinate: Codable, Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct Destination: Codable, Hashable, Identifiable, Sendable {
    public var name: String
    public var address: String
    public var coordinate: Coordinate

    public var id: String { "\(name)|\(coordinate.latitude)|\(coordinate.longitude)" }

    public init(name: String, address: String, coordinate: Coordinate) {
        self.name = name
        self.address = address
        self.coordinate = coordinate
    }
}

/// One traffic reading: how long the drive would take if you left at `date`.
public struct TravelEstimate: Codable, Hashable, Sendable {
    public var date: Date
    public var travelTime: TimeInterval

    public init(date: Date, travelTime: TimeInterval) {
        self.date = date
        self.travelTime = travelTime
    }

    public var arrival: Date { date.addingTimeInterval(travelTime) }
}

public struct TripPlan: Codable, Hashable, Sendable {
    public var destination: Destination
    /// Nil when you only want the ETA and have no deadline.
    public var arriveBy: Date?
    /// Extra time for parking, walking in, and so on.
    public var buffer: TimeInterval

    public init(destination: Destination, arriveBy: Date? = nil, buffer: TimeInterval = 0) {
        self.destination = destination
        self.arriveBy = arriveBy
        self.buffer = buffer
    }

    /// The latest moment you can leave and still be on time.
    public func leaveBy(travelTime: TimeInterval) -> Date? {
        arriveBy?.addingTimeInterval(-(travelTime + buffer))
    }
}
