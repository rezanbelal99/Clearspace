# Clearspace

A native macOS app that clears the clutter behind "System Data", shows a live storage monitor, and reminds you to clean (or cleans automatically) on a schedule. It lives in both a full window and the menu bar.

![icon](Clearspace/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png)

## Requirements

- macOS 14 Sonoma or later
- Xcode 16 or later

## Run it

1. Open `Clearspace.xcodeproj` in Xcode.
2. Select the **Clearspace** target → *Signing & Capabilities* → pick your team (a free Personal Team works).
3. Press **⌘R**.

## What it cleans

| Category | Where | Safety |
| --- | --- | --- |
| App Caches | `~/Library/Caches` | Safe |
| Logs & Diagnostics | `~/Library/Logs` | Safe |
| Xcode Derived Data | `~/Library/Developer/Xcode/DerivedData` | Safe |
| Device Support Files | `~/Library/Developer/Xcode/*DeviceSupport` | Safe |
| Simulator Caches | `~/Library/Developer/CoreSimulator/Caches` | Safe |
| Package Manager Caches | `~/.npm/_cacache`, `~/.gradle/caches` | Safe |
| Xcode Archives | `~/Library/Developer/Xcode/Archives` | Review |
| iPhone & iPad Backups | `~/Library/Application Support/MobileSync/Backup` | Review (needs Full Disk Access) |

**Safe** categories are rebuilt automatically and are the only ones automatic cleaning or the menu bar's one-click Clean will touch. **Review** categories hold your own files and are only removed from the main window after you confirm.

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and [docs/DESIGN.md](docs/DESIGN.md).
