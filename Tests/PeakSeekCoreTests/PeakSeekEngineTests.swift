import Foundation
import Testing

@testable import PeakSeekCore

private func utcDate(_ string: String) -> Date {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    guard let date = formatter.date(from: string) else {
        fatalError("Invalid test date: \(string)")
    }
    return date
}

/// 2026 Spring Festival excerpt, so engine tests never depend on which years are vendored.
private let fixtureHolidays = HolidayCalendar(years: [
    HolidayYear(
        year: 2026,
        days: [HolidayDay(name: "春节", date: "2026-02-14", isOffDay: false)]
            + (15...23).map { HolidayDay(name: "春节", date: "2026-02-\($0)", isOffDay: true) }
    ),
])

private let engine = PeakSeekEngine(holidays: fixtureHolidays)

struct PeakWindowTests {
    @Test func weekdayInsideFirstPeakWindow() {
        let now = utcDate("2026-01-07T02:30:00Z") // Wednesday
        let result = engine.evaluate(at: now)

        #expect(result.status == .peak)
        #expect(result.nextChange == utcDate("2026-01-07T04:00:00Z"))
        #expect(result.warning == nil)
    }

    @Test func weekdayBoundaryAtPeakEndIsOffPeak() {
        let now = utcDate("2026-01-07T04:00:00Z")
        let result = engine.evaluate(at: now)

        #expect(result.status == .offPeak)
        #expect(result.nextChange == utcDate("2026-01-07T06:00:00Z"))
    }

    @Test func weekdayGapBetweenPeakWindows() {
        let now = utcDate("2026-01-07T05:00:00Z")
        let result = engine.evaluate(at: now)

        #expect(result.status == .offPeak)
        #expect(result.nextChange == utcDate("2026-01-07T06:00:00Z"))
    }

    @Test func weekdayInsideSecondPeakWindow() {
        let now = utcDate("2026-01-07T09:59:59Z")
        let result = engine.evaluate(at: now)

        #expect(result.status == .peak)
        #expect(result.nextChange == utcDate("2026-01-07T10:00:00Z"))
    }

    @Test func weekdayEveningOffPeakRollsToNextDay() {
        let now = utcDate("2026-01-07T11:00:00Z")
        let result = engine.evaluate(at: now)

        #expect(result.status == .offPeak)
        #expect(result.nextChange == utcDate("2026-01-08T01:00:00Z"))
    }

    @Test func weekdayMidnightOffPeakRollsToPeakStart() {
        let now = utcDate("2026-01-07T00:30:00Z")
        let result = engine.evaluate(at: now)

        #expect(result.status == .offPeak)
        #expect(result.nextChange == utcDate("2026-01-07T01:00:00Z"))
    }

    @Test func fridayPeakRollsOverWeekendToMonday() {
        let now = utcDate("2026-01-09T08:00:00Z") // Friday
        let result = engine.evaluate(at: now)

        #expect(result.status == .peak)
        #expect(result.nextChange == utcDate("2026-01-09T10:00:00Z"))
    }

    @Test func saturdayDuringPeakClockHoursIsOffPeak() {
        let now = utcDate("2026-01-10T08:00:00Z") // Saturday
        let result = engine.evaluate(at: now)

        #expect(result.status == .offPeak)
        #expect(result.nextChange == utcDate("2026-01-12T01:00:00Z")) // Monday 01:00 UTC
    }
}

struct HolidayTests {
    @Test func weekdayHolidayIsOffPeakAndSkipsWholeHolidayStretch() {
        // Tuesday during Spring Festival 2026; holidays run through Feb 23.
        let now = utcDate("2026-02-17T08:00:00Z")
        let result = engine.evaluate(at: now)

        #expect(result.status == .offPeak)
        #expect(result.holidayName == "春节")
        #expect(result.nextChange == utcDate("2026-02-24T01:00:00Z"))
    }

    @Test func holidayNameStartsAtChinaMidnight() {
        // 16:00 UTC on Feb 14 is 00:00 on Feb 15 in China, the first holiday day.
        let result = engine.evaluate(at: utcDate("2026-02-14T16:00:00Z"))

        #expect(result.holidayName == "春节")
    }

    @Test func holidayNameEndsAtChinaMidnight() {
        // 16:00 UTC on Feb 23 is 00:00 on Feb 24 in China, the first workday after.
        let result = engine.evaluate(at: utcDate("2026-02-23T16:00:00Z"))

        #expect(result.holidayName == nil)
    }

    @Test func makeUpWorkdaySaturdayRemainsOffPeak() {
        // 2026-02-14 is a Saturday and an official make-up workday (isOffDay: false).
        let now = utcDate("2026-02-14T08:00:00Z")
        let result = engine.evaluate(at: now)

        #expect(result.status == .offPeak)
        #expect(result.nextChange == utcDate("2026-02-24T01:00:00Z"))
    }

    @Test func missingYearFallsBackToWeekdayRuleWithWarning() {
        let now = utcDate("2028-01-05T02:30:00Z") // Wednesday, 2028 is not in the fixture
        let result = engine.evaluate(at: now)

        #expect(result.status == .peak)
        #expect(result.nextChange == utcDate("2028-01-05T04:00:00Z"))
        #expect(result.warning == "No holiday data for 2028; using Mon-Fri rule.")
    }
}

struct BundledHolidayDataTests {
    /// data/holidays/*.json is the source; BundledHolidays.swift is generated from it
    /// by scripts/generate-holidays.swift. This fails if someone forgets to regenerate.
    @Test func generatedScheduleMatchesJSONSource() throws {
        let directory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/holidays")
        let files = try FileManager.default
            .contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        let decoded = try files.map { try JSONDecoder().decode(HolidayYear.self, from: Data(contentsOf: $0)) }

        #expect(!decoded.isEmpty)
        #expect(zip(files, decoded).allSatisfy { $0.lastPathComponent == "\($1.year).json" })
        #expect(decoded == BundledHolidays.years)
    }

    @Test func bundledCalendarLoadsRealSchedule() {
        // 2026 is in the past, so refreshing the vendored data never changes this.
        let bundled = HolidayCalendar.bundled()
        #expect(bundled.holidayName(onChinaDateKey: "2026-02-17") == "春节")
        #expect(bundled.holidayName(onChinaDateKey: "2026-02-14") == nil)
    }
}

struct OffPeakWindowTests {
    @Test func peakTimeReportsNextOffPeakWindow() {
        let now = utcDate("2026-01-07T02:30:00Z")
        let result = engine.evaluate(at: now)

        #expect(result.offPeakWindow == OffPeakWindow(
            start: utcDate("2026-01-07T04:00:00Z"),
            end: utcDate("2026-01-07T06:00:00Z")
        ))
    }

    @Test func offPeakTimeReportsCurrentOffPeakWindow() {
        let now = utcDate("2026-01-07T11:00:00Z")
        let result = engine.evaluate(at: now)

        #expect(result.offPeakWindow == OffPeakWindow(
            start: utcDate("2026-01-07T10:00:00Z"),
            end: utcDate("2026-01-08T01:00:00Z")
        ))
    }

    @Test func offPeakWindowStartsAtExactBoundary() {
        let now = utcDate("2026-01-07T04:00:00Z")
        let result = engine.evaluate(at: now)

        #expect(result.offPeakWindow.start == utcDate("2026-01-07T04:00:00Z"))
        #expect(result.offPeakWindow.end == utcDate("2026-01-07T06:00:00Z"))
    }
}

struct FormattingTests {
    @Test func countdownFormatsMinutePrecision() {
        #expect(PeakSeekFormat.countdown(seconds: 3900) == "1h 05m")
        #expect(PeakSeekFormat.countdown(seconds: 120) == "2m")
        #expect(PeakSeekFormat.countdown(seconds: 59) == "<1m")
        #expect(PeakSeekFormat.countdown(seconds: 0) == "<1m")
    }

    @Test func jsonPayloadHasAgreedShape() throws {
        let now = utcDate("2026-01-07T02:30:00Z")
        let evaluation = engine.evaluate(at: now)
        let localZone = TimeZone(secondsFromGMT: -3 * 3600)!
        let payload = evaluation.jsonPayload(now: now, timeZone: localZone)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(payload)
        let object = try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )

        #expect(object["status"] as? String == "peak")
        #expect(object["seconds_until_change"] as? Int == 5400)
        #expect(object["next_change_utc"] as? String == "2026-01-07T04:00:00Z")
        #expect(object["next_change_local"] as? String == "2026-01-07T01:00:00-03:00")
        #expect(object["warning"] is NSNull)
    }

    @Test func jsonPayloadIncludesWarningWhenYearMissing() throws {
        let now = utcDate("2028-01-05T02:30:00Z")
        let evaluation = engine.evaluate(at: now)
        let payload = evaluation.jsonPayload(now: now, timeZone: .gmt)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(payload)
        let object = try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )

        #expect(object["warning"] as? String == "No holiday data for 2028; using Mon-Fri rule.")
    }
}
