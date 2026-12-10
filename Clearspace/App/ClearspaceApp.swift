import AppKit
import SwiftUI

@main
struct ClearspaceApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.shared
    @AppStorage(Preferences.Key.showMenuBarExtra) private var showMenuBarExtra = true

    var body: some Scene {
        Window("Clearspace", id: WindowID.main) {
            MainView()
                .environment(model)
                .frame(minWidth: 760, minHeight: 540)
        }
        .defaultSize(width: 960, height: 640)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            CommandGroup(after: .newItem) {
                Button("Scan for Clutter") {
                    Task { await model.scan() }
                }
                .keyboardShortcut("r")
                .disabled(model.phase != .idle)
            }
        }

        MenuBarExtra(isInserted: $showMenuBarExtra) {
            MenuBarPanel()
                .environment(model)
        } label: {
            MenuBarLabel()
                .environment(model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(model)
        }
    }
}

enum WindowID {
    static let main = "main"
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            Preferences.registerDefaults()
            SystemAccess.applyDockVisibility(Preferences.showInDock)
            AppModel.shared.start()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppModel.shared.refreshPermissions()
            AppModel.shared.monitor.refresh()
        }
    }
}
