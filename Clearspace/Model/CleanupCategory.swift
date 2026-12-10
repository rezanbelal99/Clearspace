import Foundation

/// How confident we are that removing a category is harmless.
enum CleanupSafety: String, Codable, Sendable {
    /// Data that apps and tools regenerate on their own (caches, build products, logs).
    /// Eligible for automatic cleaning.
    case safe
    /// Data that is safe to remove but that the user may still want (backups, archives).
    /// Never cleaned automatically; always shown for review first.
    case review
}

enum CategoryTint: String, Sendable {
    case blue, indigo, purple, pink, orange, teal, green, gray
}

/// A kind of reclaimable data. Cleaning a category removes the *children* of each root
/// folder, never the root folder itself.
struct CleanupCategory: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let summary: String
    let symbol: String
    let tint: CategoryTint
    let safety: CleanupSafety
    let roots: [URL]
    var requiresFullDiskAccess: Bool = false

    var includedByDefault: Bool { safety == .safe }
}

enum CleanupCatalog {
    static let home = FileManager.default.homeDirectoryForCurrentUser

    private static func library(_ path: String) -> URL {
        home.appendingPathComponent("Library").appendingPathComponent(path, isDirectory: true)
    }

    private static func dot(_ path: String) -> URL {
        home.appendingPathComponent(path, isDirectory: true)
    }

    /// Top-level items that are never touched, even inside an allowed root.
    /// These are caches that system services rely on and that are expensive or risky to rebuild.
    static let protectedNames: Set<String> = [
        Bundle.main.bundleIdentifier ?? "com.rezanbelal.Clearspace",
        "com.apple.bird",
        "com.apple.cloudd",
        "CloudKit",
        "com.apple.akd",
        "FamilyCircle",
        "com.apple.HomeKit",
        "com.apple.containermanagerd",
        "com.apple.nsurlsessiond",
        ".DS_Store",
    ]

    static let all: [CleanupCategory] = [
        CleanupCategory(
            id: "app-caches",
            title: "App Caches",
            summary: "Temporary files apps keep to load faster. Apps rebuild them when needed.",
            symbol: "shippingbox.fill",
            tint: .blue,
            safety: .safe,
            roots: [library("Caches")]
        ),
        CleanupCategory(
            id: "logs",
            title: "Logs & Diagnostics",
            summary: "Diagnostic logs and crash reports written by apps.",
            symbol: "doc.text.fill",
            tint: .gray,
            safety: .safe,
            roots: [library("Logs")]
        ),
        CleanupCategory(
            id: "xcode-derived-data",
            title: "Xcode Derived Data",
            summary: "Build products and indexes. Xcode regenerates them on the next build.",
            symbol: "hammer.fill",
            tint: .indigo,
            safety: .safe,
            roots: [library("Developer/Xcode/DerivedData")]
        ),
        CleanupCategory(
            id: "device-support",
            title: "Device Support Files",
            summary: "Debug symbols for OS versions of devices you have connected. Re-downloaded on demand.",
            symbol: "iphone",
            tint: .teal,
            safety: .safe,
            roots: [
                library("Developer/Xcode/iOS DeviceSupport"),
                library("Developer/Xcode/watchOS DeviceSupport"),
                library("Developer/Xcode/tvOS DeviceSupport"),
                library("Developer/Xcode/visionOS DeviceSupport"),
            ]
        ),
        CleanupCategory(
            id: "simulator-caches",
            title: "Simulator Caches",
            summary: "Cached data for Simulator runtimes.",
            symbol: "square.stack.3d.up.fill",
            tint: .purple,
            safety: .safe,
            roots: [library("Developer/CoreSimulator/Caches")]
        ),
        CleanupCategory(
            id: "package-caches",
            title: "Package Manager Caches",
            summary: "Download caches for npm and Gradle. Homebrew, pip and Yarn live in App Caches.",
            symbol: "cube.box.fill",
            tint: .green,
            safety: .safe,
            roots: [dot(".npm/_cacache"), dot(".gradle/caches")]
        ),
        CleanupCategory(
            id: "xcode-archives",
            title: "Xcode Archives",
            summary: "Archived app builds. Keep the ones you still need to symbolicate crashes.",
            symbol: "archivebox.fill",
            tint: .orange,
            safety: .review,
            roots: [library("Developer/Xcode/Archives")]
        ),
        CleanupCategory(
            id: "device-backups",
            title: "iPhone & iPad Backups",
            summary: "Local device backups made with Finder. Often several gigabytes each.",
            symbol: "externaldrive.fill.badge.timemachine",
            tint: .pink,
            safety: .review,
            roots: [library("Application Support/MobileSync/Backup")],
            requiresFullDiskAccess: true
        ),
    ]
}
