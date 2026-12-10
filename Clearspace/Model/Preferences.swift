import Foundation

enum CleanInterval: Int, CaseIterable, Identifiable, Sendable {
    case daily = 1
    case weekly = 7
    case monthly = 30

    var id: Int { rawValue }
    var seconds: TimeInterval { TimeInterval(rawValue) * 86_400 }

    var title: String {
        switch self {
        case .daily: "Every day"
        case .weekly: "Every week"
        case .monthly: "Every month"
        }
    }
}

/// UserDefaults-backed settings. Views bind to the same keys with `@AppStorage`.
enum Preferences {
    enum Key {
        static let reminderEnabled = "reminderEnabled"
        static let reminderInterval = "reminderInterval"
        static let autoCleanEnabled = "autoCleanEnabled"
        static let autoCleanInterval = "autoCleanInterval"
        static let lowSpaceAlertEnabled = "lowSpaceAlertEnabled"
        static let lowSpaceThresholdGB = "lowSpaceThresholdGB"
        static let removalMode = "removalMode"
        static let skipRecentItems = "skipRecentItems"
        static let showInDock = "showInDock"
        static let showMenuBarExtra = "showMenuBarExtra"
        static let menuBarShowsFreeSpace = "menuBarShowsFreeSpace"
        static let selectedCategories = "selectedCategories"
        static let lastCleanDate = "lastCleanDate"
        static let lastReminderDate = "lastReminderDate"
        static let lastLowSpaceAlertDate = "lastLowSpaceAlertDate"
    }

    private static var defaults: UserDefaults { .standard }

    static func registerDefaults() {
        defaults.register(defaults: [
            Key.reminderEnabled: true,
            Key.reminderInterval: CleanInterval.weekly.rawValue,
            Key.autoCleanEnabled: false,
            Key.autoCleanInterval: CleanInterval.weekly.rawValue,
            Key.lowSpaceAlertEnabled: true,
            Key.lowSpaceThresholdGB: 20.0,
            Key.removalMode: RemovalMode.trash.rawValue,
            Key.skipRecentItems: true,
            Key.showInDock: true,
            Key.showMenuBarExtra: true,
            Key.menuBarShowsFreeSpace: false,
        ])
    }

    static var reminderEnabled: Bool { defaults.bool(forKey: Key.reminderEnabled) }
    static var autoCleanEnabled: Bool { defaults.bool(forKey: Key.autoCleanEnabled) }
    static var lowSpaceAlertEnabled: Bool { defaults.bool(forKey: Key.lowSpaceAlertEnabled) }
    static var skipRecentItems: Bool { defaults.bool(forKey: Key.skipRecentItems) }
    static var showInDock: Bool { defaults.bool(forKey: Key.showInDock) }
    static var lowSpaceThresholdBytes: Int64 { Int64(defaults.double(forKey: Key.lowSpaceThresholdGB) * 1_000_000_000) }

    static var reminderInterval: CleanInterval {
        CleanInterval(rawValue: defaults.integer(forKey: Key.reminderInterval)) ?? .weekly
    }

    static var autoCleanInterval: CleanInterval {
        CleanInterval(rawValue: defaults.integer(forKey: Key.autoCleanInterval)) ?? .weekly
    }

    static var removalMode: RemovalMode {
        RemovalMode(rawValue: defaults.string(forKey: Key.removalMode) ?? "") ?? .trash
    }

    static var selectedCategories: Set<String>? {
        get { (defaults.array(forKey: Key.selectedCategories) as? [String]).map(Set.init) }
        set { defaults.set(newValue.map { Array($0) }, forKey: Key.selectedCategories) }
    }

    static var lastCleanDate: Date? {
        get { date(Key.lastCleanDate) }
        set { setDate(newValue, Key.lastCleanDate) }
    }

    static var lastReminderDate: Date? {
        get { date(Key.lastReminderDate) }
        set { setDate(newValue, Key.lastReminderDate) }
    }

    static var lastLowSpaceAlertDate: Date? {
        get { date(Key.lastLowSpaceAlertDate) }
        set { setDate(newValue, Key.lastLowSpaceAlertDate) }
    }

    private static func date(_ key: String) -> Date? {
        let t = defaults.double(forKey: key)
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }

    private static func setDate(_ date: Date?, _ key: String) {
        defaults.set(date?.timeIntervalSince1970 ?? 0, forKey: key)
    }
}
