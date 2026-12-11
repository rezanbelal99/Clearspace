# Architecture

Clearspace is a single SwiftUI app target (macOS 14+) with three scenes that share one model.

```
ClearspaceApp
├── Window "main"        → MainView (NavigationSplitView: Overview · Clean Up · Schedule)
├── MenuBarExtra (.window) → MenuBarPanel
└── Settings             → SettingsView (General · Cleaning · Permissions)
          │
          ▼
     AppModel (@Observable, @MainActor, shared)
     ├── VolumeMonitor   polls the startup volume every 30 s, keeps a 24 h history
     ├── Scanner         measures each category's items off the main thread (read-only)
     ├── Cleaner         moves items to the Trash or deletes them, behind a path guard
     └── Scheduler       NSBackgroundActivityScheduler, hourly: reminders, auto-clean, low-space alerts
```

| Folder | Contents |
| --- | --- |
| `App/` | App entry point, `AppDelegate`, `AppModel` |
| `Model/` | `CleanupCatalog` (what can be cleaned), scan results, `Preferences` |
| `Services/` | `Scanner`, `Cleaner`, `VolumeMonitor`, `Scheduler`, `Notifier`, `SystemAccess` |
| `UI/` | Views, grouped by screen, plus shared `Components/` |

The Xcode project uses a file-system-synchronized group, so any file added under `Clearspace/` is compiled automatically.

## Safety model

Deleting files is the riskiest thing this app does, so the defaults are conservative:

1. **Catalog only.** Only direct children of the folders in `CleanupCatalog` can be removed. `Cleaner.isAllowed` re-checks every path right before removal, so no other code path can widen it.
2. **Protected names.** iCloud, CloudKit, Keychain-adjacent and similar caches are never listed (`CleanupCatalog.protectedNames`).
3. **Skip what's in use.** Items modified in the last 24 hours are skipped by default.
4. **Trash first.** The default removal mode is Move to Trash, which is reversible. Delete Immediately is opt-in.
5. **Review before removing.** Every item is listed with its size and a Show in Finder button, and can be unticked. Cleaning always asks for confirmation in the main window.
6. **Automation is limited.** Automatic cleaning and the menu bar's one-click Clean only touch *Safe* categories. Backups and archives are never removed automatically.
7. **Symlinks are never followed** when measuring or removing.
8. **Strategies.** Each category has a `CleanupStrategy`: `files` (FileManager, Trash or delete), `adminFiles` (one `rm` as root behind the standard macOS administrator prompt via `osascript`, held to that category's own roots) and `simulatorRuntimes` (`xcrun simctl runtime delete`, only for runtimes simctl still lists, followed by `simctl delete unavailable`). The last two are always permanent and never run automatically.
9. **Blocking apps.** Docker's disk image and Claude's VM are only cleaned while their app is quit; the scan marks them blocked and `Cleaner` re-checks right before removal.

## Sandbox, Full Disk Access and distribution

- **Not sandboxed.** A sandboxed app can't read `~/Library/Caches` or `~/Library/Developer` of other apps, so App Sandbox is off. This means Clearspace can't ship on the Mac App Store; distribute it as a Developer ID–signed, notarized app (hardened runtime is already on).
- **Full Disk Access is optional.** Most categories work without it. Device backups and a few protected caches need it; the app detects this and shows a banner that opens the right System Settings pane.
- **System-level clutter** needs admin rights. The simulator dyld cache is removed through the standard administrator prompt. Local Time Machine snapshots and `/private/var/folders` are still out of scope.

## Roadmap

- Privileged helper for system caches and `tmutil` local snapshot thinning
- Large & old files finder (Downloads, installers)
- Widget for Notification Center
- Unit tests for `Scanner` and `Cleaner.isAllowed`
- Developer ID signing and notarization in CI
