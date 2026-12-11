# Clearspace

A native macOS app that finds and clears the reclaimable clutter that piles up under **System Data** in *System Settings → General → Storage*: app caches, logs, Xcode build products, simulator caches and more. It shows a live storage monitor, reminds you to clean on a schedule (or cleans automatically), and lives in both a full window and the menu bar.

Built with SwiftUI for macOS 14 Sonoma and later.

<p align="center">
  <img src="Clearspace/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="128" alt="Clearspace app icon">
</p>

## Screenshots

**Overview:** free space at a glance, what's ready to clean, and your upkeep schedule.

![Clearspace Overview screen](docs/screenshots/overview.png)

**Clean Up:** every category is grouped by safety and can be reviewed before anything is removed.

![Clearspace Clean Up screen](docs/screenshots/cleanup.png)

**Schedule:** reminders, automatic cleaning and low-space alerts.

![Clearspace Schedule screen](docs/screenshots/schedule.png)

## Features

- **Storage monitor.** Live used / free space for your startup disk, with a 24-hour history chart.
- **Scan and review.** Measures every cleanup category and lists each item with its size, last-modified date and a *Show in Finder* button. Untick anything you want to keep.
- **One-click clean from the menu bar.** Cleans only the *Safe* categories you've selected.
- **Reminders.** Optional notifications daily, weekly or monthly when it's time to clean.
- **Automatic cleaning.** Optional scheduled cleaning of *Safe* categories.
- **Low-space alerts.** Get notified when free space drops below a threshold you choose.
- **Launch at login**, Full Disk Access detection, and a native Settings window.

## What it cleans

| Category | Location | Safety |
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

User locations are resolved from the current user's home folder at runtime. Nothing is hardcoded to a specific machine or account.

## Safety: what it deletes and how

Deleting files is the riskiest thing a cleaner does, so Clearspace is conservative by default.

- **Only known folders.** Clearspace only ever removes the *direct children* of the folders listed above, never the folders themselves and never anything elsewhere. Every path is re-checked against that list immediately before removal, and symlinks are never followed.
- **Protected caches are never touched.** iCloud, CloudKit, account and HomeKit caches and a few other system-service caches are excluded even though they live in `~/Library/Caches`.
- **Moves to Trash by default.** For files in your home folder, the default removal mode is *Move to Trash*, so anything can be put back. Disk space is freed when you empty the Trash. *Delete Immediately* (permanent, not recoverable) is an opt-in setting.
- **Some removals are always permanent.** Simulator runtimes are removed with `xcrun simctl runtime delete`, and the simulator system cache is removed as administrator after the standard macOS password prompt. Neither can go to the Trash, both are clearly marked, and neither ever runs automatically.
- **Apps must be quit.** Docker's disk image and the Claude desktop VM are only removed while those apps are not running, and this is re-checked right before removal.
- **Skips items in use.** Items modified in the last 24 hours are skipped by default.
- **Confirmation required in the main window.** Cleaning from the main window always shows a confirmation dialog with the total size and removal mode before anything is touched.
- **Safe vs Review.** *Safe* categories hold data that apps and tools regenerate on their own. *Review* categories (archives, simulator runtimes, Docker and VM images, device backups) can hold things you still want: they are never selected by default, never cleaned automatically or from the menu bar, and can only be removed from the main window after you confirm.
- **Automation is limited.** Automatic cleaning and the menu bar's one-click Clean only ever touch the *Safe* categories you've selected that don't need a password, using your chosen removal mode (Trash by default).
- **No other system files.** Apart from the simulator caches and runtimes above, Clearspace runs as your user and does not touch `/System`, `/Library`, `/private/var` or Time Machine snapshots.

You use Clearspace at your own risk; see the [license](LICENSE). If you rely on anything in a *Review* category (for example a device backup), keep another copy.

## Build from source

Requirements: macOS 14 or later and Xcode 16 or later.

1. Clone the repository:
   ```sh
   git clone https://github.com/rezanbelal99/Clearspace.git
   cd Clearspace
   ```
2. Open `Clearspace.xcodeproj` in Xcode.
3. Select the **Clearspace** target → **Signing & Capabilities**, and choose your own team. A free Personal Team is enough to run it locally. If Xcode complains that the bundle identifier is taken, change it to something unique to you.
4. Press **⌘R** to build and run.

To build from the command line without signing:

```sh
xcodebuild -project Clearspace.xcodeproj -scheme Clearspace -configuration Release \
  CODE_SIGNING_ALLOWED=NO build
```

### Permissions

- **Full Disk Access** is optional. Most categories work without it; iPhone & iPad backups need it. The app shows a banner that opens the right System Settings pane.
- **Notifications** are requested the first time you turn on reminders or alerts.

### Why not the Mac App Store?

Clearspace needs to read and clean other apps' caches in `~/Library`, which the App Sandbox does not allow. It is therefore built without the sandbox (hardened runtime is on) and meant to be distributed directly.

## Releases and notarization

A build signed with a free Personal Team runs on your own Mac only. To publish a release that opens without Gatekeeper warnings on other Macs, it must be signed with a **Developer ID Application** certificate and **notarized** by Apple, which requires a paid [Apple Developer Program](https://developer.apple.com/programs/) membership.

## Documentation

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): app structure, safety model, sandbox and distribution notes, roadmap
- [docs/DESIGN.md](docs/DESIGN.md): visual design notes

## License

[MIT](LICENSE)
