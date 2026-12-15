import Foundation
import PeakSeekCore

let arguments = Array(CommandLine.arguments.dropFirst())

if arguments.contains("--help") || arguments.contains("-h") {
    print(
        """
        Usage: peakseek [--json] [--version]

        Reports whether DeepSeek API pricing is currently in peak or off-peak hours.

        Options:
          --json     Emit machine-readable JSON
          --version  Show the version
          --help     Show this help

        Exit codes: 0 off-peak, 1 peak.
        """
    )
    exit(0)
}

if arguments.contains("--version") {
    // The CLI ships in PeakSeek.app/Contents/MacOS and Homebrew links it from bin/,
    // so resolve the link to reach the app bundle whose Info.plist has the version.
    let appURL = Bundle.main.executableURL?.resolvingSymlinksInPath()
        .deletingLastPathComponent()  // MacOS
        .deletingLastPathComponent()  // Contents
        .deletingLastPathComponent()  // PeakSeek.app
    let version = appURL.flatMap(Bundle.init(url:))?
        .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    print("peakseek \(version ?? "dev")")
    exit(0)
}

let unknown = arguments.filter { $0 != "--json" }
if !unknown.isEmpty {
    FileHandle.standardError.write(Data("Unknown argument(s): \(unknown.joined(separator: " "))\n".utf8))
    exit(2)
}

let now = Date()
let engine = PeakSeekEngine()
let evaluation = engine.evaluate(at: now)

if arguments.contains("--json") {
    let payload = evaluation.jsonPayload(now: now, timeZone: .current)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    if let data = try? encoder.encode(payload), let line = String(data: data, encoding: .utf8) {
        print(line)
    }
} else {
    let utc = PeakSeekFormat.timeString(evaluation.nextChange, timeZone: PeakSeekFormat.utcTimeZone)
    let local = PeakSeekFormat.timeString(evaluation.nextChange, timeZone: .current)
    let remaining = PeakSeekFormat.countdown(seconds: evaluation.nextChange.timeIntervalSince(now))
    print("\(evaluation.status.rawValue) — until \(utc) UTC (\(local) local) in \(remaining)")
}

if let warning = evaluation.warning {
    FileHandle.standardError.write(Data((warning + "\n").utf8))
}

exit(evaluation.status == .peak ? 1 : 0)
