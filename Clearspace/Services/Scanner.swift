import Foundation

/// Measures the reclaimable items of a category. Pure and synchronous so it can run on any
/// background task; it never modifies the file system.
struct Scanner: Sendable {
    /// Items touched more recently than this are skipped, since an app is probably using them.
    var recentThreshold: TimeInterval = 0
    var protectedNames: Set<String> = CleanupCatalog.protectedNames

    func scan(_ category: CleanupCategory) -> CategoryScan {
        var result: CategoryScan
        switch category.strategy {
        case .files, .adminFiles:
            result = scanFiles(category)
        case .simulatorRuntimes:
            result = scanRuntimes(category)
        }
        result.blockedBy = Shell.runningApp(category.blockingApps)?.name
        return result
    }

    private func scanRuntimes(_ category: CleanupCategory) -> CategoryScan {
        let runtimes = SimulatorRuntimes.list()
        var newestPerPlatform: [String: String] = [:]
        for runtime in runtimes {
            let current = newestPerPlatform[runtime.platform] ?? ""
            if runtime.version.compare(current, options: .numeric) == .orderedDescending {
                newestPerPlatform[runtime.platform] = runtime.version
            }
        }
        let items = runtimes.filter { $0.size > 0 }.map { runtime in
            var label = "\(runtime.platform) \(runtime.version) (\(runtime.build))"
            // "SimRuntime.iOS-27-2-iPhone19-4" is a runtime built for one device model only.
            let parts = (runtime.runtimeIdentifier.components(separatedBy: ".").last ?? "").components(separatedBy: "-")
            if parts.dropFirst().contains(where: { $0.contains(where: \.isLetter) }) {
                label += " · for one device model"
            }
            label += runtime.deviceCount == 1 ? " · 1 simulator" : " · \(runtime.deviceCount) simulators"
            return ScannedItem(
                url: runtime.path,
                size: runtime.size,
                lastModified: runtime.lastUsed,
                label: label,
                removalToken: runtime.identifier,
                includedByDefault: runtime.version != newestPerPlatform[runtime.platform]
            )
        }
        return CategoryScan(
            categoryID: category.id,
            items: items.sorted { $0.size > $1.size },
            skippedRecentCount: 0,
            isInaccessible: false
        )
    }

    private func scanFiles(_ category: CleanupCategory) -> CategoryScan {
        let fm = FileManager.default
        let threshold = category.honorsRecentSkip ? recentThreshold : 0
        let cutoff = threshold > 0 ? Date().addingTimeInterval(-threshold) : nil
        var items: [ScannedItem] = []
        var skippedRecent = 0
        var inaccessible = false

        for root in category.roots {
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: root.path, isDirectory: &isDirectory), isDirectory.boolValue else {
                continue
            }
            let children: [URL]
            do {
                children = try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: [])
            } catch {
                inaccessible = true
                continue
            }
            for child in children where !protectedNames.contains(child.lastPathComponent) {
                let (size, newest) = Self.measure(child)
                guard size > 0 else { continue }
                if let cutoff, let newest, newest > cutoff {
                    skippedRecent += 1
                    continue
                }
                items.append(ScannedItem(url: child, size: size, lastModified: newest))
            }
        }

        items.sort { $0.size > $1.size }
        return CategoryScan(
            categoryID: category.id,
            items: items,
            skippedRecentCount: skippedRecent,
            isInaccessible: inaccessible
        )
    }

    private static let keys: [URLResourceKey] = [
        .isRegularFileKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey, .contentModificationDateKey,
    ]

    /// Allocated size on disk (what actually frees up) and the newest modification date inside.
    /// Symbolic links are never followed.
    static func measure(_ url: URL) -> (size: Int64, newest: Date?) {
        let keySet = Set(keys)
        guard let values = try? url.resourceValues(forKeys: keySet) else { return (0, nil) }
        if values.isSymbolicLink == true { return (0, nil) }

        var newest = values.contentModificationDate
        if values.isRegularFile == true {
            return (allocated(values), newest)
        }

        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [],
            errorHandler: { _, _ in true }
        ) else { return (0, newest) }

        var total: Int64 = 0
        while let file = enumerator.nextObject() as? URL {
            guard let v = try? file.resourceValues(forKeys: keySet) else { continue }
            if let date = v.contentModificationDate, date > (newest ?? .distantPast) {
                newest = date
            }
            if v.isRegularFile == true {
                total += allocated(v)
            }
        }
        return (total, newest)
    }

    private static func allocated(_ v: URLResourceValues) -> Int64 {
        Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
    }
}
