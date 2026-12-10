import Foundation

/// Removes scanned items. Every path is re-checked against the catalog before it is touched,
/// so a bug elsewhere can never turn into deleting something outside a known cache folder.
struct Cleaner: Sendable {
    let mode: RemovalMode

    func remove(_ items: [ScannedItem]) -> CleanResult {
        let fm = FileManager.default
        var result = CleanResult(mode: mode)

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
                }
                result.removedBytes += item.size
                result.removedCount += 1
            } catch {
                result.failures.append(CleanFailure(url: item.url, reason: error.localizedDescription))
            }
        }
        return result
    }

    /// An item is removable only if it is a direct child of a catalog root and not protected.
    static func isAllowed(_ url: URL) -> Bool {
        if CleanupCatalog.protectedNames.contains(url.lastPathComponent) { return false }
        let parent = normalized(url.deletingLastPathComponent())
        return CleanupCatalog.all
            .flatMap(\.roots)
            .contains { normalized($0) == parent }
    }

    private static func normalized(_ url: URL) -> String {
        var path = url.standardizedFileURL.resolvingSymlinksInPath().path
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        return path
    }
}
