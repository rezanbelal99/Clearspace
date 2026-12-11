import Foundation
import Observation

/// The single source of truth shared by the main window, the menu bar panel and the scheduler.
@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    enum Phase: Equatable {
        case idle
        case scanning
        case cleaning
    }

    let monitor = VolumeMonitor()
    let categories = CleanupCatalog.all

    private(set) var phase: Phase = .idle
    private(set) var scans: [String: CategoryScan] = [:]
    private(set) var lastScanDate: Date?
    private(set) var lastResult: CleanResult?
    private(set) var hasFullDiskAccess = SystemAccess.hasFullDiskAccess

    /// Categories the user has chosen to clean. Persisted.
    var selectedCategoryIDs: Set<String> {
        didSet { Preferences.selectedCategories = selectedCategoryIDs }
    }

    /// Individual items the user unticked while reviewing. Kept for the session only.
    var excludedItems: Set<URL> = []

    /// Every item seen this session, so items unticked by default stay as the user left them.
    @ObservationIgnored private var seenItems: Set<URL> = []
    @ObservationIgnored private var scheduler: Scheduler?
    @ObservationIgnored private var started = false

    private init() {
        Preferences.registerDefaults()
        selectedCategoryIDs = Preferences.selectedCategories
            ?? Set(CleanupCatalog.all.filter(\.includedByDefault).map(\.id))
    }

    func start() {
        guard !started else { return }
        started = true
        monitor.start()
        let scheduler = Scheduler(model: self)
        self.scheduler = scheduler
        scheduler.start()
        Task { await scan() }
    }

    // MARK: Derived values

    var hasScanned: Bool { lastScanDate != nil }

    func scan(for category: CleanupCategory) -> CategoryScan? {
        scans[category.id]
    }

    func includedItems(in category: CleanupCategory) -> [ScannedItem] {
        guard let scan = scans[category.id], scan.blockedBy == nil else { return [] }
        return scan.items.filter { !excludedItems.contains($0.url) }
    }

    func selectedSize(of category: CleanupCategory) -> Int64 {
        includedItems(in: category).reduce(0) { $0 + $1.size }
    }

    /// Total of everything found, regardless of selection.
    var foundTotal: Int64 {
        scans.values.reduce(0) { $0 + $1.totalSize }
    }

    /// Total that a Clean right now would remove.
    var selectedTotal: Int64 {
        categories
            .filter { selectedCategoryIDs.contains($0.id) }
            .reduce(0) { $0 + selectedSize(of: $1) }
    }

    /// Selected categories that are safe for one-click and automatic cleaning: user-owned,
    /// rebuildable, no password, nothing permanent.
    var safeSelectedIDs: Set<String> {
        Set(categories.filter { $0.isAutoCleanable && selectedCategoryIDs.contains($0.id) }.map(\.id))
    }

    /// Selected categories that will ask for an administrator password.
    var selectedNeedsAdmin: Bool {
        categories.contains { $0.needsAdmin && isSelected($0) && selectedSize(of: $0) > 0 }
    }

    /// Selected bytes that are deleted permanently whatever the removal mode.
    var selectedPermanentTotal: Int64 {
        categories
            .filter { $0.isAlwaysPermanent && isSelected($0) }
            .reduce(0) { $0 + selectedSize(of: $1) }
    }

    var safeSelectedTotal: Int64 {
        categories
            .filter { safeSelectedIDs.contains($0.id) }
            .reduce(0) { $0 + selectedSize(of: $1) }
    }

    var needsFullDiskAccess: Bool {
        !hasFullDiskAccess && categories.contains { $0.requiresFullDiskAccess || scans[$0.id]?.isInaccessible == true }
    }

    func isSelected(_ category: CleanupCategory) -> Bool {
        selectedCategoryIDs.contains(category.id)
    }

    func setSelected(_ category: CleanupCategory, _ selected: Bool) {
        if selected { selectedCategoryIDs.insert(category.id) } else { selectedCategoryIDs.remove(category.id) }
    }

    func setIncluded(_ item: ScannedItem, _ included: Bool) {
        if included { excludedItems.remove(item.url) } else { excludedItems.insert(item.url) }
    }

    // MARK: Actions

    func refreshPermissions() {
        hasFullDiskAccess = SystemAccess.hasFullDiskAccess
    }

    func scan() async {
        guard phase == .idle else { return }
        phase = .scanning
        refreshPermissions()

        let scanner = Scanner(recentThreshold: Preferences.skipRecentItems ? 24 * 60 * 60 : 0)
        let categories = self.categories
        let results = await withTaskGroup(of: CategoryScan.self) { group in
            for category in categories {
                group.addTask(priority: .utility) { scanner.scan(category) }
            }
            var collected: [String: CategoryScan] = [:]
            for await scan in group { collected[scan.categoryID] = scan }
            return collected
        }

        scans = results
        excludedItems = excludedItems.filter { url in results.values.contains { $0.items.contains { $0.url == url } } }
        for item in results.values.flatMap(\.items) where !seenItems.contains(item.url) {
            seenItems.insert(item.url)
            if !item.includedByDefault { excludedItems.insert(item.url) }
        }
        lastScanDate = .now
        phase = .idle
    }

    /// Cleans the selected items. `categoryIDs` narrows the set (used by automatic cleaning).
    @discardableResult
    func clean(categoryIDs: Set<String>? = nil, mode: RemovalMode = Preferences.removalMode) async -> CleanResult {
        guard phase == .idle else { return CleanResult(mode: mode) }
        let ids = categoryIDs ?? selectedCategoryIDs
        let groups = categories
            .filter { ids.contains($0.id) }
            .map { (category: $0, items: includedItems(in: $0)) }
            .filter { !$0.items.isEmpty }
        guard !groups.isEmpty else { return CleanResult(mode: mode) }

        phase = .cleaning
        let result = await Task.detached(priority: .userInitiated) {
            Cleaner(mode: mode).remove(groups)
        }.value

        lastResult = result
        Preferences.lastCleanDate = result.date
        phase = .idle
        monitor.refresh()
        await scan()
        return result
    }

    /// Automatic cleaning only ever touches `.safe` categories the user has selected.
    func autoClean() async -> CleanResult {
        await scan()
        return await clean(categoryIDs: safeSelectedIDs)
    }
}
