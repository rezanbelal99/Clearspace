import Foundation

/// Removes scanned items. Every path is re-checked against the catalog before it is touched,
/// so a bug elsewhere can never turn into deleting something outside a known cache folder.
struct Cleaner: Sendable {
    let mode: RemovalMode

    /// Removes the given items, category by category, using each category's strategy.
    func remove(_ groups: [(category: CleanupCategory, items: [ScannedItem])]) -> CleanResult {
        var result = CleanResult(mode: mode)
        for (category, items) in groups where !items.isEmpty {
            if let app = Shell.runningApp(category.blockingApps) {
                for item in items {
                    result.failures.append(CleanFailure(url: item.url, reason: "Quit \(app.name) first."))
                }
                continue
            }
            switch category.strategy {
            case .files:
                removeFiles(items, into: &result)
            case .adminFiles:
                removeAsAdministrator(items, category: category, into: &result)
            case .simulatorRuntimes:
                removeRuntimes(items, into: &result)
            }
        }
        return result
    }

    private func removeFiles(_ items: [ScannedItem], into result: inout CleanResult) {
        let fm = FileManager.default
        for item in items {
            guard Self.isAllowed(item.url) else {
                result.failures.append(CleanFailure(url: item.url, reason: "Outside the locations Clearspace manages."))
                continue
            }
            do {
                switch mode {
                case .trash:
                    try fm.trashItem(at: item.url, resultingItemURL: nil)
                case .delete:
                    try fm.removeItem(at: item.url)
                    result.freedBytes += item.size
                }
                result.removedBytes += item.size
                result.removedCount += 1
            } catch {
                result.failures.append(CleanFailure(url: item.url, reason: error.localizedDescription))
            }
        }
    }

    /// Root-owned items: one `rm` for all of them behind a single password prompt.
    private func removeAsAdministrator(_ items: [ScannedItem], category: CleanupCategory, into result: inout CleanResult) {
        // Admin removal runs as root, so hold it to this category's own roots only.
        let allowed = items.filter { Self.isAllowed($0.url, roots: category.roots) }
        for item in items where !Self.isAllowed(item.url, roots: category.roots) {
            result.failures.append(CleanFailure(url: item.url, reason: "Outside the locations Clearspace manages."))
        }
        guard !allowed.isEmpty else { return }

        let paths = allowed.map { Shell.quote($0.url.path) }.joined(separator: " ")
        if let error = Shell.runAsAdministrator(
            "/bin/rm -rf -- \(paths)",
            prompt: "Clearspace wants to remove \(category.title)."
        ) {
            for item in allowed {
                result.failures.append(CleanFailure(url: item.url, reason: error))
            }
            return
        }
        for item in allowed {
            if FileManager.default.fileExists(atPath: item.url.path) {
                result.failures.append(CleanFailure(url: item.url, reason: "Still present after removal."))
            } else {
                result.removedBytes += item.size
                result.freedBytes += item.size
                result.removedCount += 1
            }
        }
    }

    /// Simulator runtimes go through simctl, and only ones simctl still lists right now.
    private func removeRuntimes(_ items: [ScannedItem], into result: inout CleanResult) {
        let current = Set(SimulatorRuntimes.list().map(\.identifier))
        var removedAny = false
        for item in items {
            guard let id = item.removalToken, current.contains(id) else {
                result.failures.append(CleanFailure(url: item.url, reason: "This runtime is no longer installed."))
                continue
            }
            if let error = SimulatorRuntimes.delete(identifier: id) {
                result.failures.append(CleanFailure(url: item.url, reason: error))
            } else {
                removedAny = true
                result.removedBytes += item.size
                result.freedBytes += item.size
                result.removedCount += 1
            }
        }
        if removedAny { SimulatorRuntimes.deleteUnavailableDevices() }
    }

    /// An item is removable only if it is a direct child of a catalog root and not protected.
    static func isAllowed(_ url: URL, roots: [URL] = CleanupCatalog.all.flatMap(\.roots)) -> Bool {
        if CleanupCatalog.protectedNames.contains(url.lastPathComponent) { return false }
        let parent = normalized(url.deletingLastPathComponent())
        return roots.contains { normalized($0) == parent }
    }

    private static func normalized(_ url: URL) -> String {
        var path = url.standardizedFileURL.resolvingSymlinksInPath().path
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        return path
    }
}
