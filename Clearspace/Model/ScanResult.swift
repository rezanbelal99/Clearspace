import Foundation

/// One removable item: a direct child of a category root.
struct ScannedItem: Identifiable, Hashable, Sendable {
    let url: URL
    let size: Int64
    /// Newest modification date found anywhere inside the item.
    let lastModified: Date?

    var id: URL { url }
    var name: String { url.lastPathComponent }
}

struct CategoryScan: Sendable {
    let categoryID: String
    var items: [ScannedItem]
    /// Items skipped because they were used recently (likely in use by a running app).
    var skippedRecentCount: Int
    /// True when at least one root exists but could not be read (usually missing Full Disk Access).
    var isInaccessible: Bool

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
