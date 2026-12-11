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

/// How a category finds and removes its items.
enum CleanupStrategy: String, Sendable {
    /// Children of `roots` the user owns. Moved to the Trash or deleted with FileManager.
    case files
    /// Children of `roots` owned by root. Deleted permanently through one administrator
    /// password prompt; they can't go to the Trash.
    case adminFiles
    /// Simulator runtimes listed by `xcrun simctl runtime list`. Deleted permanently with
    /// `xcrun simctl runtime delete`, which is the same thing Xcode's Platforms settings does.
    case simulatorRuntimes
}

/// An app that must not be running while a category is cleaned, because it uses the data.
struct BlockingApp: Hashable, Sendable {
    let bundleID: String
    let name: String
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
    var strategy: CleanupStrategy = .files
    /// Apps that must be quit first. While one runs, the category is listed but can't be cleaned.
    var blockingApps: [BlockingApp] = []
    /// Whether the "skip items used in the last 24 hours" preference applies. Off for categories
    /// that are guarded by `blockingApps` instead, since their data is touched every time the app runs.
    var honorsRecentSkip: Bool = true
    /// A short caveat shown under the summary, such as "Asks for your password".
    var note: String?

    var needsAdmin: Bool { strategy == .adminFiles }

    /// Removal can't go through the Trash, whatever the removal mode says.
    var isAlwaysPermanent: Bool { strategy != .files }

    /// Only plain, user-owned, rebuildable data is cleaned without a person in the loop:
    /// never anything that needs a password, is permanent, or holds the user's own data.
    var isAutoCleanable: Bool { safety == .safe && strategy == .files }

    var includedByDefault: Bool { isAutoCleanable }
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
            summary: "Download caches for npm, Gradle, NuGet, pnpm, Bun, Cargo, uv and Prisma. Re-downloaded on the next install.",
            symbol: "cube.box.fill",
            tint: .green,
            safety: .safe,
            roots: [
                dot(".npm/_cacache"),
                dot(".gradle/caches"),
                dot(".nuget/packages"),
                library("pnpm/store"),
                dot(".bun/install/cache"),
                dot(".cargo/registry/cache"),
                dot(".cache/uv"),
                dot(".cache/prisma"),
                dot(".cache/codex-runtimes"),
            ]
        ),
        CleanupCategory(
            id: "simulator-system-cache",
            title: "Simulator System Cache",
            summary: "Shared system libraries Simulator prepares for each macOS version. Rebuilt the next time a simulator boots.",
            symbol: "cpu.fill",
            tint: .purple,
            safety: .safe,
            roots: [URL(fileURLWithPath: "/Library/Developer/CoreSimulator/Caches/dyld", isDirectory: true)],
            strategy: .adminFiles,
            honorsRecentSkip: false,
            note: "Asks for your administrator password. Deleted permanently."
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
            id: "simulator-runtimes",
            title: "Simulator Runtimes",
            summary: "iOS, watchOS, tvOS and visionOS versions installed for Simulator. Xcode can download them again.",
            symbol: "iphone.gen3",
            tint: .indigo,
            safety: .review,
            roots: [],
            strategy: .simulatorRuntimes,
            note: "Deleted permanently. Simulators that use a removed runtime are removed too."
        ),
        CleanupCategory(
            id: "docker-disk",
            title: "Docker Disk Image",
            summary: "The virtual disk holding every Docker image, container and volume. Docker starts with an empty one next time.",
            symbol: "server.rack",
            tint: .blue,
            safety: .review,
            roots: [library("Containers/com.docker.docker/Data/vms/0/data")],
            blockingApps: [BlockingApp(bundleID: "com.docker.docker", name: "Docker")],
            honorsRecentSkip: false,
            note: "Erases all containers, images and volumes. To keep them, run docker system prune instead."
        ),
        CleanupCategory(
            id: "claude-vm",
            title: "Claude Desktop VM",
            summary: "The virtual machine Claude uses to run code. Downloaded again the next time it's needed.",
            symbol: "shippingbox.circle.fill",
            tint: .orange,
            safety: .review,
            roots: [library("Application Support/Claude/vm_bundles")],
            blockingApps: [BlockingApp(bundleID: "com.anthropic.claudefordesktop", name: "Claude")],
            honorsRecentSkip: false,
            note: "Quit Claude first."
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
