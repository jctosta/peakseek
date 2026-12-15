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

private let engine = PeakSeekEngine()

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

    @Test func makeUpWorkdaySaturdayRemainsOffPeak() {
        // 2026-02-14 is a Saturday and an official make-up workday (isOffDay: false).
        let now = utcDate("2026-02-14T08:00:00Z")
        let result = engine.evaluate(at: now)

        #expect(result.status == .offPeak)
        #expect(result.nextChange == utcDate("2026-02-24T01:00:00Z"))
    }

    @Test func missingYearFallsBackToWeekdayRuleWithWarning() {
        let now = utcDate("2028-01-05T02:30:00Z") // Wednesday, 2028 has no vendored data
        let result = engine.evaluate(at: now)

        #expect(result.status == .peak)
        #expect(result.nextChange == utcDate("2028-01-05T04:00:00Z"))
        #expect(result.warning == "No holiday data for 2028; using Mon-Fri rule.")
    }

    @Test func bundledCalendarContainsVendoredYears() {
        let bundled = HolidayCalendar.bundled()
        #expect(bundled.availableYears == [2025, 2026, 2027])
        #expect(bundled.holidayName(onUTCDateKey: "2026-02-17") == "春节")
        #expect(bundled.holidayName(onUTCDateKey: "2026-02-14") == nil)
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
