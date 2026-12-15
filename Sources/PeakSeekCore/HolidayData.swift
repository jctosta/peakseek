import Foundation

/// A single entry from the `holiday-cn` yearly schedule.
public struct HolidayDay: Codable, Hashable, Sendable {
    public let name: String
    public let date: String
    public let isOffDay: Bool

    public init(name: String, date: String, isOffDay: Bool) {
        self.name = name
        self.date = date
        self.isOffDay = isOffDay
    }
}

/// A yearly schedule from `NateScarlet/holiday-cn`.
public struct HolidayYear: Codable, Hashable, Sendable {
    public let year: Int
    public let papers: [String]?
    public let days: [HolidayDay]

    public init(year: Int, papers: [String]? = nil, days: [HolidayDay]) {
        self.year = year
        self.papers = papers
        self.days = days
    }
}

/// Chinese public holidays loaded from vendored `holiday-cn` JSON.
///
/// Only days marked `isOffDay: true` are kept: per DeepSeek's literal rule all
/// weekend days (including make-up workdays) are already off-peak, and the
/// remaining weekdays only need to know whether they are a holiday.
public struct HolidayCalendar: Sendable {
    private let offDays: [String: String]
    private let knownYears: Set<Int>

    public init(years: [HolidayYear]) {
        var offDays: [String: String] = [:]
        var knownYears = Set<Int>()
        for year in years {
            knownYears.insert(year.year)
            for day in year.days where day.isOffDay {
                offDays[day.date] = day.name
            }
        }
        self.offDays = offDays
        self.knownYears = knownYears
    }

    /// Loads every `*.json` file bundled under `Resources/holidays`.
    public static func bundled() -> HolidayCalendar {
        var years: [HolidayYear] = []
        let decoder = JSONDecoder()
        let urls = Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: "holidays") ?? []
        for url in urls {
            if let data = try? Data(contentsOf: url),
               let year = try? decoder.decode(HolidayYear.self, from: data) {
                years.append(year)
            }
        }
        return HolidayCalendar(years: years)
    }

    public func hasData(forYear year: Int) -> Bool {
        knownYears.contains(year)
    }

    /// Returns the holiday name for a UTC `yyyy-MM-dd` key, or nil if it is not an off day.
    public func holidayName(onUTCDateKey key: String) -> String? {
        offDays[key]
    }

    public var availableYears: [Int] {
        knownYears.sorted()
    }
}
