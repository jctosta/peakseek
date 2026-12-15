import Foundation

public enum PricePeriod: String, Sendable {
    case peak = "peak"
    case offPeak = "off-peak"
}

public struct OffPeakWindow: Equatable, Sendable {
    public let start: Date
    public let end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = end
    }
}

public struct Evaluation: Equatable, Sendable {
    public let status: PricePeriod
    public let nextChange: Date
    public let offPeakWindow: OffPeakWindow
    public let holidayName: String?
    public let warning: String?

    public init(
        status: PricePeriod,
        nextChange: Date,
        offPeakWindow: OffPeakWindow,
        holidayName: String?,
        warning: String?
    ) {
        self.status = status
        self.nextChange = nextChange
        self.offPeakWindow = offPeakWindow
        self.holidayName = holidayName
        self.warning = warning
    }
}

/// Pure, clock-injected evaluator of DeepSeek peak/off-peak pricing.
///
/// Peak hours are 01:00-04:00 and 06:00-10:00 UTC, Monday through Friday,
/// excluding Chinese public holidays. All other hours are off-peak.
public struct PeakSeekEngine: Sendable {
    public let holidays: HolidayCalendar

    public init(holidays: HolidayCalendar = .bundled()) {
        self.holidays = holidays
    }

    public func evaluate(at date: Date) -> Evaluation {
        var missingYears = Set<Int>()
        let current = status(at: date, missingYears: &missingYears)
        let nextChange = nextTransition(
            after: date,
            from: current,
            missingYears: &missingYears
        )

        let window: OffPeakWindow
        if current == .offPeak {
            let start = offPeakStart(atOrBefore: date, missingYears: &missingYears)
            window = OffPeakWindow(start: start, end: nextChange)
        } else {
            let start = nextChange
            let end = nextTransition(
                after: start,
                from: .offPeak,
                missingYears: &missingYears
            )
            window = OffPeakWindow(start: start, end: end)
        }

        let holidayName = holidays.holidayName(onChinaDateKey: chinaDayKey(date))

        return Evaluation(
            status: current,
            nextChange: nextChange,
            offPeakWindow: window,
            holidayName: holidayName,
            warning: warning(for: missingYears)
        )
    }

    // MARK: - Rule evaluation

    private func status(at date: Date, missingYears: inout Set<Int>) -> PricePeriod {
        let components = Self.utcCalendar.dateComponents([.year, .weekday, .hour], from: date)
        let year = components.year ?? 0
        if !holidays.hasData(forYear: year) {
            missingYears.insert(year)
        }

        let weekday = components.weekday ?? 0
        // Gregorian weekday: 1 = Sunday, 7 = Saturday.
        if weekday == 1 || weekday == 7 {
            return .offPeak
        }
        // Peak hours are 09:00-18:00 in China, so they never straddle a China
        // midnight and the UTC weekday above always matches the China date here.
        if holidays.holidayName(onChinaDateKey: chinaDayKey(date)) != nil {
            return .offPeak
        }

        let hour = components.hour ?? 0
        if (hour >= 1 && hour < 4) || (hour >= 6 && hour < 10) {
            return .peak
        }
        return .offPeak
    }

    /// `yyyy-MM-dd` in China Standard Time, the calendar holiday-cn dates use.
    private func chinaDayKey(_ date: Date) -> String {
        let components = Self.chinaCalendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 0,
            components.month ?? 0,
            components.day ?? 0
        )
    }

    // MARK: - Transitions

    private func nextTransition(
        after date: Date,
        from current: PricePeriod,
        missingYears: inout Set<Int>
    ) -> Date {
        var boundary = Self.utcCalendar.dateInterval(of: .hour, for: date)?.end
            ?? date.addingTimeInterval(3600)
        // Status only changes on UTC hour boundaries; a year of hours is ample
        // headroom for the longest Chinese holiday stretch.
        for _ in 0..<(24 * 400) {
            let newStatus = status(at: boundary, missingYears: &missingYears)
            if newStatus != current {
                return boundary
            }
            boundary = boundary.addingTimeInterval(3600)
        }
        return boundary
    }

    private func offPeakStart(atOrBefore date: Date, missingYears: inout Set<Int>) -> Date {
        var boundary = Self.utcCalendar.dateInterval(of: .hour, for: date)?.start ?? date
        for _ in 0..<(24 * 400) {
            let previous = boundary.addingTimeInterval(-3600)
            let previousStatus = status(at: previous, missingYears: &missingYears)
            if previousStatus != .offPeak {
                return boundary
            }
            boundary = previous
        }
        return boundary
    }

    private func warning(for missingYears: Set<Int>) -> String? {
        guard !missingYears.isEmpty else { return nil }
        let years = missingYears.sorted().map(String.init).joined(separator: ", ")
        return "No holiday data for \(years); using Mon-Fri rule."
    }

    private static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }()

    private static let chinaCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        // China has used fixed UTC+8 with no daylight saving since 1991.
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        return calendar
    }()
}
