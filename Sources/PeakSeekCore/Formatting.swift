import Foundation

public enum PeakSeekFormat {
    public static let utcTimeZone = TimeZone(secondsFromGMT: 0) ?? .gmt

    /// Minute-precision countdown such as `1h 05m`, `2m`, or `<1m`.
    public static func countdown(seconds: TimeInterval) -> String {
        let totalMinutes = Int(max(0, seconds)) / 60
        if totalMinutes <= 0 {
            return "<1m"
        }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            return "\(hours)h \(String(format: "%02d", minutes))m"
        }
        return "\(minutes)m"
    }

    /// 24-hour wall clock time (`HH:mm`) in the given time zone.
    public static func timeString(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        formatter.timeZone = timeZone
        return formatter.string(from: date)
    }

    /// 24-hour wall clock time with weekday (`EEE HH:mm`) in the given time zone.
    public static func dayAndTimeString(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE HH:mm"
        formatter.timeZone = timeZone
        return formatter.string(from: date)
    }

    public static func iso8601(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = timeZone
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }
}

public struct EvaluationJSON: Equatable, Sendable {
    public let status: String
    public let secondsUntilChange: Int
    public let nextChangeUTC: String
    public let nextChangeLocal: String
    public let warning: String?

    public init(
        status: String,
        secondsUntilChange: Int,
        nextChangeUTC: String,
        nextChangeLocal: String,
        warning: String?
    ) {
        self.status = status
        self.secondsUntilChange = secondsUntilChange
        self.nextChangeUTC = nextChangeUTC
        self.nextChangeLocal = nextChangeLocal
        self.warning = warning
    }
}

extension EvaluationJSON: Codable {
    private enum CodingKeys: String, CodingKey {
        case status
        case secondsUntilChange = "seconds_until_change"
        case nextChangeUTC = "next_change_utc"
        case nextChangeLocal = "next_change_local"
        case warning
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        status = try container.decode(String.self, forKey: .status)
        secondsUntilChange = try container.decode(Int.self, forKey: .secondsUntilChange)
        nextChangeUTC = try container.decode(String.self, forKey: .nextChangeUTC)
        nextChangeLocal = try container.decode(String.self, forKey: .nextChangeLocal)
        warning = try container.decodeIfPresent(String.self, forKey: .warning)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(status, forKey: .status)
        try container.encode(secondsUntilChange, forKey: .secondsUntilChange)
        try container.encode(nextChangeUTC, forKey: .nextChangeUTC)
        try container.encode(nextChangeLocal, forKey: .nextChangeLocal)
        if let warning {
            try container.encode(warning, forKey: .warning)
        } else {
            try container.encodeNil(forKey: .warning)
        }
    }
}

extension Evaluation {
    public func jsonPayload(now: Date, timeZone: TimeZone) -> EvaluationJSON {
        EvaluationJSON(
            status: status.rawValue,
            secondsUntilChange: max(0, Int(nextChange.timeIntervalSince(now))),
            nextChangeUTC: PeakSeekFormat.iso8601(nextChange, timeZone: PeakSeekFormat.utcTimeZone),
            nextChangeLocal: PeakSeekFormat.iso8601(nextChange, timeZone: timeZone),
            warning: warning
        )
    }
}
