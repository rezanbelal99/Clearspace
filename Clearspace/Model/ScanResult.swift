import Foundation

/// One removable item: a direct child of a category root.
struct ScannedItem: Identifiable, Hashable, Sendable {
    let url: URL
    let size: Int64
    /// Newest modification date found anywhere inside the item.
    let lastModified: Date?
    /// A friendlier name than the file name, such as "iOS 26.1 (23B86)".
    var label: String? = nil
    /// What the removal tool needs to identify the item, such as a simulator runtime identifier.
    var removalToken: String? = nil
    /// False for items that are usually worth keeping, such as the newest runtime of a platform.
    /// They are listed unticked the first time they are seen.
    var includedByDefault: Bool = true

    var id: URL { url }
    var name: String { label ?? url.lastPathComponent }
}

struct CategoryScan: Sendable {
    let categoryID: String
    var items: [ScannedItem]
    /// Items skipped because they were used recently (likely in use by a running app).
    var skippedRecentCount: Int
    /// True when at least one root exists but could not be read (usually missing Full Disk Access).
    var isInaccessible: Bool
    /// Name of a running app that has to be quit before this category can be cleaned.
    var blockedBy: String? = nil

    var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }
}

struct CleanFailure: Identifiable, Hashable, Sendable {
    let url: URL
    let reason: String
    var id: URL { url }
}

struct CleanResult: Sendable {
    var removedBytes: Int64 = 0
    var removedCount: Int = 0
    var failures: [CleanFailure] = []
    var mode: RemovalMode = .trash
    var date: Date = .now
    /// Part of `removedBytes` deleted permanently, so already free (runtimes, admin items,
    /// or everything in Delete Immediately mode).
    var freedBytes: Int64 = 0
}

enum RemovalMode: String, CaseIterable, Identifiable, Sendable {
    /// Move items to the Trash. Reversible until the Trash is emptied.
    case trash
    /// Delete immediately. Frees space right away, not reversible.
    case delete

    var id: String { rawValue }

    var title: String {
        switch self {
        case .trash: "Move to Trash"
        case .delete: "Delete Immediately"
        }
    }
}
