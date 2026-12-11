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
| Package Manager Caches | `~/.npm/_cacache`, `~/.gradle/caches`, `~/.nuget/packages`, pnpm, Bun, Cargo, uv, Prisma | Safe |
| Simulator System Cache | `/Library/Developer/CoreSimulator/Caches/dyld` | Safe, asks for admin password, never automatic |
| Xcode Archives | `~/Library/Developer/Xcode/Archives` | Review |
| Simulator Runtimes | `xcrun simctl runtime list` (stored in `/System/Library/AssetsV2`) | Review, deleted permanently via `simctl`; newest version per platform starts unticked |
| Docker Disk Image | `~/Library/Containers/com.docker.docker/Data/vms/0/data` | Review, only while Docker is quit |
| Claude Desktop VM | `~/Library/Application Support/Claude/vm_bundles` | Review, only while Claude is quit |
| iPhone & iPad Backups | `~/Library/Application Support/MobileSync/Backup` | Review (needs Full Disk Access) |

These are the big hidden parts of "System Data" on a developer Mac: simulator runtimes and Docker's disk image alone are often 30–60 GB.

**Safe** categories are rebuilt automatically and, unless they need a password, are the only ones automatic cleaning or the menu bar's one-click Clean will touch. **Review** categories hold your own files and are only removed from the main window after you confirm.

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and [docs/DESIGN.md](docs/DESIGN.md).
