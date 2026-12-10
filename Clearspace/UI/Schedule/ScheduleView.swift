import SwiftUI
import UserNotifications

struct ScheduleView: View {
    @AppStorage(Preferences.Key.reminderEnabled) private var reminderEnabled = true
    @AppStorage(Preferences.Key.reminderInterval) private var reminderInterval = CleanInterval.weekly.rawValue
    @AppStorage(Preferences.Key.autoCleanEnabled) private var autoCleanEnabled = false
    @AppStorage(Preferences.Key.autoCleanInterval) private var autoCleanInterval = CleanInterval.weekly.rawValue
    @AppStorage(Preferences.Key.lowSpaceAlertEnabled) private var lowSpaceAlertEnabled = true
    @AppStorage(Preferences.Key.lowSpaceThresholdGB) private var lowSpaceThresholdGB = 20.0
    @AppStorage(Preferences.Key.removalMode) private var removalModeRaw = RemovalMode.trash.rawValue

    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        Form {
            if notificationStatus == .denied {
                Section {
                    HStack {
                        Label("Notifications are turned off for Clearspace.", systemImage: "bell.slash.fill")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Open Settings") { SystemAccess.openNotificationSettings() }
                    }
                }
            }

            Section {
                Toggle(isOn: $reminderEnabled) {
                    RowLabel(
                        symbol: "bell.badge.fill",
                        tint: .red,
                        title: "Remind me to clean",
                        detail: "A gentle notification when there's more than 500 MB to clear."
                    )
                }
                Picker("Frequency", selection: $reminderInterval) {
                    ForEach(CleanInterval.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .disabled(!reminderEnabled || autoCleanEnabled)
            } header: {
                Text("Reminders")
            }

            Section {
                Toggle(isOn: $autoCleanEnabled) {
                    RowLabel(
                        symbol: "wand.and.stars",
                        tint: .indigo,
                        title: "Clean automatically",
                        detail: "Only categories marked “Safe to remove” that you've selected. Backups and archives are never touched."
                    )
                }
                Picker("Frequency", selection: $autoCleanInterval) {
                    ForEach(CleanInterval.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .disabled(!autoCleanEnabled)
                Picker("Removed items", selection: $removalModeRaw) {
                    ForEach(RemovalMode.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .disabled(!autoCleanEnabled)
            } header: {
                Text("Automatic Cleaning")
            } footer: {
                Text("Clearspace checks hourly while it's running. Add it to Login Items in Settings so it's always on.")
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle(isOn: $lowSpaceAlertEnabled) {
                    RowLabel(
                        symbol: "exclamationmark.triangle.fill",
                        tint: .orange,
                        title: "Warn when space is low",
                        detail: "At most once a day."
                    )
                }
                LabeledContent("Warn below") {
                    HStack(spacing: 10) {
                        Slider(value: $lowSpaceThresholdGB, in: 5...100, step: 5)
                            .frame(width: 200)
                        Text("\(Int(lowSpaceThresholdGB)) GB")
                            .monospacedDigit()
                            .frame(width: 50, alignment: .trailing)
                    }
                }
                .disabled(!lowSpaceAlertEnabled)
            } header: {
                Text("Storage Alerts")
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
        .navigationTitle("Schedule")
        .task { notificationStatus = await Notifier.authorizationStatus() }
        .onChange(of: reminderEnabled) { _, on in if on { requestNotifications() } }
        .onChange(of: autoCleanEnabled) { _, on in if on { requestNotifications() } }
        .onChange(of: lowSpaceAlertEnabled) { _, on in if on { requestNotifications() } }
    }

    private func requestNotifications() {
        Task {
            await Notifier.requestAuthorization()
            notificationStatus = await Notifier.authorizationStatus()
        }
    }
}

struct RowLabel: View {
    let symbol: String
    let tint: Color
    let title: String
    var detail: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol, tint: tint, size: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
