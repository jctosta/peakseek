import AppKit
import PeakSeekCore
import SwiftUI

@MainActor
final class PeakSeekModel: ObservableObject {
    @Published private(set) var evaluation: Evaluation
    @Published private(set) var now: Date

    private let engine: PeakSeekEngine
    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?

    init(engine: PeakSeekEngine = PeakSeekEngine()) {
        self.engine = engine
        let current = Date()
        self.now = current
        self.evaluation = engine.evaluate(at: current)
        scheduleNextTick(after: current)

        // Timers do not fire during sleep, so catch up as soon as the Mac wakes.
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func refresh() {
        let current = Date()
        now = current
        evaluation = engine.evaluate(at: current)
        scheduleNextTick(after: current)
    }

    /// Ticks on whole wall-clock minutes. Status changes land on whole UTC hours,
    /// so the icon flips at the change instead of up to a minute later.
    private func scheduleNextTick(after date: Date) {
        timer?.invalidate()
        let nextMinute = Date(
            timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60 + 60
        )
        let timer = Timer(fire: nextMinute, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    var statusImage: NSImage {
        evaluation.status == .peak ? StatusGlyph.peak : StatusGlyph.offPeak
    }

    var statusTitle: String {
        evaluation.status == .peak ? "Peak hours" : "Off-peak hours"
    }

    var countdownLine: String {
        let remaining = PeakSeekFormat.countdown(seconds: evaluation.nextChange.timeIntervalSince(now))
        let utc = PeakSeekFormat.timeString(evaluation.nextChange, timeZone: PeakSeekFormat.utcTimeZone)
        let local = PeakSeekFormat.timeString(evaluation.nextChange, timeZone: .autoupdatingCurrent)
        return "Changes in \(remaining) — \(utc) UTC (\(local) local)"
    }

    var offPeakWindowLine: String {
        let window = evaluation.offPeakWindow
        let localZone = TimeZone.autoupdatingCurrent
        let startUtc = PeakSeekFormat.dayAndTimeString(window.start, timeZone: PeakSeekFormat.utcTimeZone)
        let endUtc = PeakSeekFormat.dayAndTimeString(window.end, timeZone: PeakSeekFormat.utcTimeZone)
        let startLocal = PeakSeekFormat.dayAndTimeString(window.start, timeZone: localZone)
        let endLocal = PeakSeekFormat.dayAndTimeString(window.end, timeZone: localZone)
        return "Off-peak window: \(startUtc) – \(endUtc) UTC (\(startLocal) – \(endLocal) local)"
    }
}

struct MenuBarLabel: View {
    @ObservedObject var model: PeakSeekModel

    var body: some View {
        Image(nsImage: model.statusImage)
            .accessibilityLabel("PeakSeek — \(model.statusTitle)")
            .help("PeakSeek — \(model.statusTitle)")
    }
}

struct DetailsView: View {
    @ObservedObject var model: PeakSeekModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(nsImage: model.statusImage)
                    .renderingMode(.template)
                    .foregroundStyle(model.evaluation.status == .peak ? .orange : .blue)
                Text(model.statusTitle)
                    .font(.headline)
            }

            Text(model.countdownLine)
                .font(.callout)

            Text(model.offPeakWindowLine)
                .font(.caption)
                .foregroundStyle(.secondary)

            if let holiday = model.evaluation.holidayName {
                Label("Chinese public holiday: \(holiday)", systemImage: "calendar")
                    .font(.caption)
            }

            if let warning = model.evaluation.warning {
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Divider()

            HStack {
                Button("Refresh") {
                    model.refresh()
                }
                Spacer()
                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
        .padding(16)
        .frame(width: 320, alignment: .leading)
        .onAppear {
            model.refresh()
        }
    }
}

@main
struct PeakSeekApp: App {
    @StateObject private var model = PeakSeekModel()

    var body: some Scene {
        MenuBarExtra {
            DetailsView(model: model)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}
