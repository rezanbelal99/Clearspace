import Foundation
import Observation

struct VolumeSnapshot: Equatable, Sendable {
    var name: String
    var total: Int64
    /// Space available for important usage. Includes purgeable space macOS can free on demand,
    /// which matches what Finder and System Settings report.
    var available: Int64

    var used: Int64 { max(total - available, 0) }
    var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }
    var freeFraction: Double { 1 - usedFraction }

    static let placeholder = VolumeSnapshot(name: "Macintosh HD", total: 0, available: 0)
}

struct StorageSample: Identifiable, Sendable {
    let date: Date
    let available: Int64
    var id: Date { date }
}

/// Polls the startup volume and keeps a short in-memory history for the trend chart.
@MainActor
@Observable
final class VolumeMonitor {
    private(set) var snapshot: VolumeSnapshot = .placeholder
    private(set) var history: [StorageSample] = []

    @ObservationIgnored private var timer: Timer?
    private let maxSamples = 24 * 60 * 2 // a day at 30 second intervals

    init() {
        refresh()
    }

    func start(interval: TimeInterval = 30) {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        timer.tolerance = interval / 4
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func refresh() {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
            .volumeLocalizedNameKey,
        ]
        guard let values = try? home.resourceValues(forKeys: keys) else { return }

        let total = Int64(values.volumeTotalCapacity ?? 0)
        let available = values.volumeAvailableCapacityForImportantUsage
            ?? Int64(values.volumeAvailableCapacity ?? 0)

        let next = VolumeSnapshot(
            name: values.volumeLocalizedName ?? "Macintosh HD",
            total: total,
            available: available
        )
        if next != snapshot { snapshot = next }

        history.append(StorageSample(date: .now, available: available))
        if history.count > maxSamples {
            history.removeFirst(history.count - maxSamples)
        }
    }
}
