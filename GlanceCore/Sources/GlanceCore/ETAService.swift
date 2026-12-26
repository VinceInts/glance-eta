#if canImport(MapKit)
import CoreLocation
import MapKit

/// Live driving times from Apple Maps. No API key or server needed.
public enum ETAService {
    public static func estimate(from origin: Coordinate, to destination: Coordinate) async throws -> TravelEstimate {
        let request = MKDirections.Request()
        request.source = mapItem(origin)
        request.destination = mapItem(destination)
        request.transportType = .automobile
        let response = try await MKDirections(request: request).calculateETA()
        return TravelEstimate(date: .now, travelTime: response.expectedTravelTime)
    }

    private static func mapItem(_ point: Coordinate) -> MKMapItem {
        MKMapItem(placemark: MKPlacemark(coordinate: point.clLocation.coordinate))
    }
}

extension Coordinate {
    public init(_ location: CLLocation) {
        self.init(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
    }

    public var clLocation: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }
}
#endif
