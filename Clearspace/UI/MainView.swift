import SwiftUI

enum SidebarItem: String, CaseIterable, Identifiable {
    case overview, cleanup, schedule

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: "Overview"
        case .cleanup: "Clean Up"
        case .schedule: "Schedule"
        }
    }

    var symbol: String {
        switch self {
        case .overview: "internaldrive"
        case .cleanup: "sparkles"
        case .schedule: "calendar.badge.clock"
        }
    }
}

struct MainView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: SidebarItem? = .overview

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(SidebarItem.allCases) { item in
                    NavigationLink(value: item) {
                        Label(item.title, systemImage: item.symbol)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 240)
            .safeAreaInset(edge: .bottom) {
                SidebarStorageFooter()
                    .padding(12)
            }
        } detail: {
            switch selection ?? .overview {
            case .overview: OverviewView(navigate: { selection = $0 })
            case .cleanup: CleanupView()
            case .schedule: ScheduleView()
            }
        }
    }
}

/// A small persistent readout at the foot of the sidebar.
private struct SidebarStorageFooter: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let snapshot = model.monitor.snapshot
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(snapshot.name)
                    .font(.caption.weight(.medium))
                Spacer()
                Text("\(ByteFormat.string(snapshot.available)) free")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            ProgressView(value: snapshot.usedFraction)
                .progressViewStyle(.linear)
                .tint(Theme.usageColor(snapshot.usedFraction))
        }
    }
}
