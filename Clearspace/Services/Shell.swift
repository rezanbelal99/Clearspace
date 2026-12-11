import AppKit
import Foundation

/// Runs command-line tools with fixed argument lists (no shell, so nothing is interpolated).
enum Shell {
    struct Output: Sendable {
        let status: Int32
        let stdout: Data
        let stderr: String

        var succeeded: Bool { status == 0 }
    }

    static func run(_ executable: String, _ arguments: [String]) -> Output {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        do {
            try process.run()
        } catch {
            return Output(status: -1, stdout: Data(), stderr: error.localizedDescription)
        }
        // Read before waiting so a large output can't fill the pipe and deadlock.
        let data = out.fileHandleForReading.readDataToEndOfFile()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Output(
            status: process.terminationStatus,
            stdout: data,
            stderr: String(decoding: errData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    /// Quotes a string for a POSIX shell: wraps it in single quotes and escapes any inside.
    static func quote(_ string: String) -> String {
        "'" + string.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// Runs `command` as root after macOS shows its standard administrator password prompt.
    /// Returns nil on success, or the reason it failed (including the user cancelling).
    static func runAsAdministrator(_ command: String, prompt: String) -> String? {
        let escaped = { (s: String) in
            s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        }
        let script = "do shell script \"\(escaped(command))\" with prompt \"\(escaped(prompt))\" with administrator privileges"
        let output = run("/usr/bin/osascript", ["-e", script])
        if output.succeeded { return nil }
        if output.stderr.contains("-128") { return "Cancelled." }
        return output.stderr.isEmpty ? "Failed with status \(output.status)." : output.stderr
    }

    static func runningApp(_ apps: [BlockingApp]) -> BlockingApp? {
        apps.first { !NSRunningApplication.runningApplications(withBundleIdentifier: $0.bundleID).isEmpty }
    }
}

/// Reads and removes Simulator runtimes through `xcrun simctl`.
enum SimulatorRuntimes {
    struct Runtime: Sendable {
        let identifier: String
        let platform: String
        let version: String
        let build: String
        let path: URL
        let size: Int64
        let lastUsed: Date?
        let runtimeIdentifier: String
        /// Simulators created with this runtime.
        var deviceCount: Int = 0
    }

    static var isAvailable: Bool {
        FileManager.default.isExecutableFile(atPath: "/usr/bin/xcrun")
            && Shell.run("/usr/bin/xcode-select", ["-p"]).succeeded
    }

    static func list() -> [Runtime] {
        guard isAvailable else { return [] }
        let output = Shell.run("/usr/bin/xcrun", ["simctl", "runtime", "list", "-j"])
        guard output.succeeded,
              let json = try? JSONSerialization.jsonObject(with: output.stdout) as? [String: [String: Any]]
        else { return [] }

        let devices = deviceCounts()
        let iso = ISO8601DateFormatter()
        return json.compactMap { key, value in
            guard let pathString = value["path"] as? String else { return nil }
            let platform = (value["platformIdentifier"] as? String)
                .flatMap { $0.components(separatedBy: ".").last }
                .map(platformName) ?? "Simulator"
            return Runtime(
                identifier: (value["identifier"] as? String) ?? key,
                platform: platform,
                version: (value["version"] as? String) ?? "",
                build: (value["build"] as? String) ?? "",
                path: assetFolder(of: URL(fileURLWithPath: pathString)),
                size: (value["sizeBytes"] as? NSNumber)?.int64Value ?? 0,
                lastUsed: (value["lastUsedAt"] as? String).flatMap { iso.date(from: $0) },
                runtimeIdentifier: (value["runtimeIdentifier"] as? String) ?? "",
                deviceCount: devices[(value["runtimeIdentifier"] as? String) ?? ""] ?? 0
            )
        }
    }

    /// Number of simulators per runtime identifier.
    private static func deviceCounts() -> [String: Int] {
        let output = Shell.run("/usr/bin/xcrun", ["simctl", "list", "devices", "-j"])
        guard output.succeeded,
              let json = try? JSONSerialization.jsonObject(with: output.stdout) as? [String: Any],
              let devices = json["devices"] as? [String: [Any]]
        else { return [:] }
        return devices.mapValues(\.count)
    }

    /// Deletes one runtime by identifier. Returns nil on success, or the reason it failed.
    static func delete(identifier: String) -> String? {
        let output = Shell.run("/usr/bin/xcrun", ["simctl", "runtime", "delete", identifier])
        if output.succeeded { return nil }
        return output.stderr.isEmpty ? "simctl failed with status \(output.status)." : output.stderr
    }

    /// Removes simulators whose runtime no longer exists.
    static func deleteUnavailableDevices() {
        _ = Shell.run("/usr/bin/xcrun", ["simctl", "delete", "unavailable"])
    }

    /// Runtimes report a path deep inside their asset folder; show and select the folder itself.
    private static func assetFolder(of url: URL) -> URL {
        var candidate = url
        while candidate.path != "/" {
            if candidate.pathExtension == "asset" { return candidate }
            candidate.deleteLastPathComponent()
        }
        return url
    }

    private static func platformName(_ raw: String) -> String {
        switch raw.lowercased() {
        case "iphonesimulator": "iOS"
        case "appletvsimulator": "tvOS"
        case "watchsimulator": "watchOS"
        case "xrsimulator": "visionOS"
        default: raw
        }
    }
}
