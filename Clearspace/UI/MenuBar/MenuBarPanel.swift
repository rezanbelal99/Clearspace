import AppKit
import SwiftUI

struct MenuBarLabel: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Preferences.Key.menuBarShowsFreeSpace) private var showsFreeSpace = false

    var body: some View {
        if showsFreeSpace {
            Text(ByteFormat.string(model.monitor.snapshot.available))
        } else {
            Image(systemName: model.monitor.snapshot.usedFraction > 0.92 ? "internaldrive.fill" : "internaldrive")
        }
    }
}

struct MenuBarPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @AppStorage(Preferences.Key.removalMode) private var removalModeRaw = RemovalMode.trash.rawValue
    @State private var justCleaned: CleanResult?

    var body: some View {
        let snapshot = model.monitor.snapshot

        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                ZStack {
                    StorageRing(fraction: snapshot.usedFraction, lineWidth: 6, tint: Theme.usageColor(snapshot.usedFraction))
                    Text("\(Int((snapshot.usedFraction * 100).rounded()))%")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }
                .frame(width: 54, height: 54)

                VStack(alignment: .leading, spacing: 2) {
                    SizeText(bytes: snapshot.available, size: 24)
                    Text("available on \(snapshot.name)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }

            reclaimRow

            Divider()

            HStack {
                Button {
                    openWindow(id: WindowID.main)
                    NSApplication.shared.activate()
                } label: {
                    Label("Open Clearspace", systemImage: "macwindow")
                }
                Spacer()
                SettingsLink {
                    Image(systemName: "gearshape")
                }
                .help("Settings")
                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Image(systemName: "power")
                }
                .help("Quit Clearspace")
            }
            .buttonStyle(.borderless)
            .labelStyle(.titleAndIcon)
        }
        .padding(16)
        .frame(width: 320)
    }

    @ViewBuilder
    private var reclaimRow: some View {
        HStack(spacing: 12) {
            IconTile(symbol: "sparkles", tint: Theme.reclaimable, size: 30)
            VStack(alignment: .leading, spacing: 1) {
                if let justCleaned {
                    Text("Cleaned \(ByteFormat.string(justCleaned.removedBytes))")
                        .font(.body.weight(.medium))
                    Text(justCleaned.mode == .trash ? "Moved to Trash" : "Space freed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(model.hasScanned ? ByteFormat.string(model.safeSelectedTotal) : "Scanning…")
                        .font(.body.weight(.medium))
                        .monospacedDigit()
                    Text("Caches & logs ready to clean")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button {
                Task {
                    justCleaned = await model.clean(categoryIDs: model.safeSelectedIDs, mode: RemovalMode(rawValue: removalModeRaw) ?? .trash)
                }
            } label: {
                if model.phase == .cleaning {
                    ProgressView().controlSize(.small)
                } else {
                    Text("Clean")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.safeSelectedTotal == 0 || model.phase != .idle)
            .help("Cleans the selected Safe categories. Backups and archives are only cleaned from the main window.")
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }
}
