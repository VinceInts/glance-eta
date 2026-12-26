import Foundation

public enum TripMath {
    /// How many minutes the drive has grown (positive) or shrunk (negative)
    /// across the readings taken within `window` of the newest one.
    public static func trendMinutes(_ samples: [TravelEstimate], window: TimeInterval = 600) -> Int {
        guard let latest = samples.max(by: { $0.date < $1.date }) else { return 0 }
        let recent = samples.filter { latest.date.timeIntervalSince($0.date) <= window }
        guard let oldest = recent.min(by: { $0.date < $1.date }) else { return 0 }
        return Int(((latest.travelTime - oldest.travelTime) / 60).rounded())
    }

    /// Turns a picked clock time into the next moment it occurs, so choosing
    /// 7:00 at 11 PM means tomorrow morning.
    public static func nextOccurrence(of time: Date, after now: Date, calendar: Calendar = .current) -> Date {
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        return calendar.nextDate(after: now, matching: parts, matchingPolicy: .nextTime) ?? time
    }

    /// "32 min" or "1 hr 5 min". Rounds up, because arriving late is the worse mistake.
    public static func durationText(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int((seconds / 60).rounded(.up)))
        if minutes < 60 { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) hr" : "\(minutes / 60) hr \(rest) min"
    }

    public static func trendText(_ minutes: Int) -> String {
        switch minutes {
        case 0: return "Steady"
        case 1...: return "Up \(minutes) min"
        default: return "Down \(-minutes) min"
        }
    }
}
