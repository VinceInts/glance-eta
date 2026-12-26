import Foundation

/// What the app and the widget both need, kept in their shared App Group.
public struct SharedStore {
    public static let appGroup = "group.com.vinceints.glanceeta"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = nil) {
        self.defaults = defaults ?? UserDefaults(suiteName: Self.appGroup) ?? .standard
    }

    public var plan: TripPlan? {
        get { read("plan") }
        nonmutating set { write(newValue, "plan") }
    }

    public var lastEstimate: TravelEstimate? {
        get { read("lastEstimate") }
        nonmutating set { write(newValue, "lastEstimate") }
    }

    /// Used by the widget when it can't get a location of its own.
    public var lastOrigin: Coordinate? {
        get { read("lastOrigin") }
        nonmutating set { write(newValue, "lastOrigin") }
    }

    public var places: [Destination] {
        get { read("places") ?? [] }
        nonmutating set { write(newValue, "places") }
    }

    /// Moves a place to the top of the saved list, adding it if it's new.
    public func remember(_ place: Destination, limit: Int = 12) {
        places = Array(([place] + places.filter { $0.id != place.id }).prefix(limit))
    }

    private func read<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private func write<T: Encodable>(_ value: T?, _ key: String) {
        guard let value, let data = try? JSONEncoder().encode(value) else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(data, forKey: key)
    }
}
