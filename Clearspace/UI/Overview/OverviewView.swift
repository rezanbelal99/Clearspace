import Charts
import SwiftUI

struct OverviewView: View {
    @Environment(AppModel.self) private var model
    var navigate: (SidebarItem) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                StorageHeroCard()

                if model.needsFullDiskAccess {
                    FullDiskAccessBanner()
                }

                HStack(alignment: .top, spacing: 20) {
                    ReclaimableCard(navigate: navigate)
                    AutomationCard(navigate: navigate)
                }

                TrendCard()
            }
            .padding(Theme.pagePadding)
            .frame(maxWidth: 880)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Overview")
        .toolbar {
            ToolbarItem {
                ScanButton()
            }
        }
    }
}

struct ScanButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Button {
            Task { await model.scan() }
        } label: {
            if model.phase == .scanning {
                ProgressView().controlSize(.small)
            } else {
                Label("Scan", systemImage: "arrow.clockwise")
            }
        }
        .help("Scan for clutter")
        .disabled(model.phase != .idle)
    }
}

private struct StorageHeroCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let snapshot = model.monitor.snapshot
        Card(padding: 24) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Eyebrow(snapshot.name)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            SizeText(bytes: snapshot.available, size: 40)
                            Text("available")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text("\(ByteFormat.string(snapshot.used)) of \(ByteFormat.string(snapshot.total)) used")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }

                StorageBar(snapshot: snapshot, reclaimable: model.selectedTotal)

                HStack(spacing: 20) {
                    LegendDot(
                        color: Theme.usageColor(snapshot.usedFraction),
                        title: "Used",
                        value: ByteFormat.string(max(snapshot.used - model.selectedTotal, 0))
                    )
                    LegendDot(
                        color: Theme.reclaimable,
                        title: "Reclaimable",
                        value: model.hasScanned ? ByteFormat.string(model.selectedTotal) : "Not scanned"
                    )
                    LegendDot(
                        color: Color.primary.opacity(0.15),
                        title: "Free",
                        value: ByteFormat.string(snapshot.available)
                    )
                }
            }
        }
    }
}

private struct ReclaimableCard: View {
    @Environment(AppModel.self) private var model
    var navigate: (SidebarItem) -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                Label("Ready to clean", systemImage: "sparkles")
                    .font(.headline)
                    .foregroundStyle(Theme.reclaimable)

                if model.phase == .scanning && !model.hasScanned {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Scanning…").foregroundStyle(.secondary)
                    }
                    .frame(height: 40)
                } else {
                    SizeText(bytes: model.selectedTotal, size: 30)
                }

                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                Button {
                    navigate(.cleanup)
                } label: {
                    Text("Review & Clean")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!model.hasScanned)
            }
        }
        .frame(minHeight: 220)
    }

    private var subtitle: String {
        guard let date = model.lastScanDate else { return "Scanning caches, logs and developer files." }
        let count = model.categories.filter { model.isSelected($0) && model.selectedSize(of: $0) > 0 }.count
        return "Across \(count) selected \(count == 1 ? "category" : "categories"). Scanned \(date.formatted(.relative(presentation: .named)))."
    }
}

private struct AutomationCard: View {
    var navigate: (SidebarItem) -> Void
    @AppStorage(Preferences.Key.autoCleanEnabled) private var autoClean = false
    @AppStorage(Preferences.Key.autoCleanInterval) private var autoInterval = CleanInterval.weekly.rawValue
    @AppStorage(Preferences.Key.reminderEnabled) private var reminders = true
    @AppStorage(Preferences.Key.reminderInterval) private var reminderInterval = CleanInterval.weekly.rawValue
    @AppStorage(Preferences.Key.lastCleanDate) private var lastClean: Double = 0

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                Label("Upkeep", systemImage: "calendar.badge.clock")
                    .font(.headline)
                    .foregroundStyle(.tint)

                VStack(alignment: .leading, spacing: 4) {
                    Text(statusTitle)
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                    Text(lastCleanText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                Button {
                    navigate(.schedule)
                } label: {
                    Text("Change Schedule")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.large)
            }
        }
        .frame(minHeight: 220)
    }

    private var statusTitle: String {
        if autoClean {
            return "Cleans automatically \(intervalWord(autoInterval))"
        }
        if reminders {
            return "Reminds you \(intervalWord(reminderInterval))"
        }
        return "Manual cleaning"
    }

    private var lastCleanText: String {
        lastClean > 0
            ? "Last cleaned \(Date(timeIntervalSince1970: lastClean).formatted(.relative(presentation: .named)))."
            : "Not cleaned yet."
    }

    private func intervalWord(_ raw: Int) -> String {
        switch CleanInterval(rawValue: raw) ?? .weekly {
        case .daily: "daily"
        case .weekly: "weekly"
        case .monthly: "monthly"
        }
    }
}

private struct TrendCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Free space")
                        .font(.headline)
                    Spacer()
                    Text("Since Clearspace opened")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if model.monitor.history.count < 2 {
                    Text("Collecting samples…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else {
                    Chart(model.monitor.history) { sample in
                        AreaMark(
                            x: .value("Time", sample.date),
                            y: .value("Free (GB)", Double(sample.available) / 1_000_000_000)
                        )
                        .foregroundStyle(
                            .linearGradient(
                                colors: [Color.accentColor.opacity(0.35), Color.accentColor.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.monotone)

                        LineMark(
                            x: .value("Time", sample.date),
                            y: .value("Free (GB)", Double(sample.available) / 1_000_000_000)
                        )
                        .foregroundStyle(Color.accentColor)
                        .interpolationMethod(.monotone)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .chartYAxis {
                        AxisMarks(position: .leading) { value in
                            AxisGridLine()
                            AxisValueLabel {
                                if let gb = value.as(Double.self) {
                                    Text("\(gb, format: .number.precision(.fractionLength(0))) GB")
                                }
                            }
                        }
                    }
                    .frame(height: 140)
                }
            }
        }
    }
}

struct FullDiskAccessBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Card(padding: 16) {
            HStack(spacing: 14) {
                IconTile(symbol: "lock.shield.fill", tint: .blue, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Allow Full Disk Access to find more")
                        .font(.headline)
                    Text("Some folders, like device backups, are protected by macOS. Clearspace only reads them to measure size and never removes anything without asking.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button("Open Settings") {
                    SystemAccess.openFullDiskAccessSettings()
                }
            }
        }
    }
}
