import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettings()
                .tabItem { Label("General", systemImage: "gearshape") }
            CleaningSettings()
                .tabItem { Label("Cleaning", systemImage: "sparkles") }
            PermissionsSettings()
                .tabItem { Label("Permissions", systemImage: "lock.shield") }
        }
        .frame(width: 520)
        .scenePadding()
    }
}

private struct GeneralSettings: View {
    @AppStorage(Preferences.Key.showInDock) private var showInDock = true
    @AppStorage(Preferences.Key.showMenuBarExtra) private var showMenuBarExtra = true
    @AppStorage(Preferences.Key.menuBarShowsFreeSpace) private var menuBarShowsFreeSpace = false
    @State private var launchAtLogin = SystemAccess.launchesAtLogin
    @State private var loginError: String?

    var body: some View {
        Form {
            Section {
                Toggle("Open at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            try SystemAccess.setLaunchesAtLogin(enabled)
                            loginError = nil
                        } catch {
                            loginError = error.localizedDescription
                            launchAtLogin = SystemAccess.launchesAtLogin
                        }
                    }
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
            }
            Section("Appearance") {
                Toggle("Show in Dock", isOn: $showInDock)
                    .onChange(of: showInDock) { _, visible in
                        SystemAccess.applyDockVisibility(visible)
                    }
                Toggle("Show in menu bar", isOn: $showMenuBarExtra)
                    .disabled(!showInDock && showMenuBarExtra) // keep at least one way back in
                Toggle("Show free space in menu bar", isOn: $menuBarShowsFreeSpace)
                    .disabled(!showMenuBarExtra)
            }
        }
        .formStyle(.grouped)
    }
}

private struct CleaningSettings: View {
    @AppStorage(Preferences.Key.removalMode) private var removalModeRaw = RemovalMode.trash.rawValue
    @AppStorage(Preferences.Key.skipRecentItems) private var skipRecentItems = true

    var body: some View {
        Form {
            Section {
                Picker("Removed items", selection: $removalModeRaw) {
                    ForEach(RemovalMode.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .pickerStyle(.radioGroup)
            } footer: {
                Text("Moving to Trash lets you restore anything. Space is freed once the Trash is emptied.")
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("Skip items used in the last 24 hours", isOn: $skipRecentItems)
            } footer: {
                Text("Avoids removing files that open apps are using right now.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct PermissionsSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    if model.hasFullDiskAccess {
                        Label("Granted", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button("Open Settings") { SystemAccess.openFullDiskAccessSettings() }
                    }
                } label: {
                    RowLabel(
                        symbol: "lock.shield.fill",
                        tint: .blue,
                        title: "Full Disk Access",
                        detail: "Needed to measure protected folders like device backups. Optional."
                    )
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { model.refreshPermissions() }
    }
}
