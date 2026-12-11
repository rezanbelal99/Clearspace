import AppKit
import SwiftUI

struct CleanupView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Preferences.Key.removalMode) private var removalModeRaw = RemovalMode.trash.rawValue
    @State private var expanded: Set<String> = []
    @State private var confirming = false
    @State private var showResult = false

    private var removalMode: RemovalMode { RemovalMode(rawValue: removalModeRaw) ?? .trash }

    var body: some View {
        List {
            if model.needsFullDiskAccess {
                FullDiskAccessBanner()
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            }

            Section {
                ForEach(model.categories.filter { $0.safety == .safe }) { category in
                    CategoryRow(category: category, isExpanded: binding(for: category))
                }
            } header: {
                SectionTitle(
                    title: "Safe to remove",
                    detail: "Rebuilt automatically by apps and tools. Automatic cleaning skips anything that needs your password."
                )
            }

            Section {
                ForEach(model.categories.filter { $0.safety == .review }) { category in
                    CategoryRow(category: category, isExpanded: binding(for: category))
                }
            } header: {
                SectionTitle(
                    title: "Review before removing",
                    detail: "Your own data, or things that take a while to get back. Never cleaned automatically."
                )
            }
        }
        .listStyle(.inset(alternatesRowBackgrounds: false))
        .navigationTitle("Clean Up")
        .toolbar {
            ToolbarItem { ScanButton() }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            actionBar
        }
        .confirmationDialog(
            "\(removalMode == .trash ? "Move" : "Delete") \(ByteFormat.string(model.selectedTotal)) of files?",
            isPresented: $confirming
        ) {
            Button(removalMode.title, role: removalMode == .delete ? .destructive : nil) {
                Task {
                    await model.clean(mode: removalMode)
                    showResult = true
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(confirmationMessage)
        }
        .sheet(isPresented: $showResult) {
            if let result = model.lastResult {
                CleanResultSheet(result: result)
            }
        }
    }

    private var confirmationMessage: String {
        var lines: [String] = [
            removalMode == .trash
                ? "Items go to the Trash, so you can put them back. Space is freed when you empty the Trash."
                : "Items are removed right away and can't be restored.",
        ]
        let permanent = model.selectedPermanentTotal
        if permanent > 0, removalMode == .trash {
            lines.append("\(ByteFormat.string(permanent)) of simulator runtimes and system caches can't go to the Trash and will be deleted permanently.")
        }
        if model.selectedNeedsAdmin {
            lines.append("macOS will ask for your administrator password.")
        }
        return lines.joined(separator: "\n\n")
    }

    private var actionBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Selected")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    SizeText(bytes: model.selectedTotal, size: 20)
                }

                Spacer()

                Picker("Removal", selection: $removalModeRaw) {
                    ForEach(RemovalMode.allCases) { mode in
                        Text(mode.title).tag(mode.rawValue)
                    }
                }
                .labelsHidden()
                .fixedSize()

                Button {
                    confirming = true
                } label: {
                    HStack(spacing: 6) {
                        if model.phase == .cleaning {
                            ProgressView().controlSize(.small)
                        }
                        Text(model.phase == .cleaning ? "Cleaning…" : "Clean")
                    }
                    .frame(minWidth: 90)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(model.selectedTotal == 0 || model.phase != .idle)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(.bar)
    }

    private func binding(for category: CleanupCategory) -> Binding<Bool> {
        Binding(
            get: { expanded.contains(category.id) },
            set: { open in
                if open { expanded.insert(category.id) } else { expanded.remove(category.id) }
            }
        )
    }
}

private struct SectionTitle: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 12)
        .padding(.bottom, 4)
        .textCase(nil)
    }
}

private struct CategoryRow: View {
    @Environment(AppModel.self) private var model
    let category: CleanupCategory
    @Binding var isExpanded: Bool

    var body: some View {
        let scan = model.scan(for: category)
        let size = model.selectedSize(of: category)
        let hasItems = !(scan?.items.isEmpty ?? true)
        let blockedBy = scan?.blockedBy

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Toggle("", isOn: Binding(
                    get: { model.isSelected(category) },
                    set: { model.setSelected(category, $0) }
                ))
                .toggleStyle(.checkbox)
                .labelsHidden()
                .disabled(!hasItems || blockedBy != nil)

                IconTile(symbol: category.symbol, tint: category.tint.color, size: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(category.title)
                        .font(.body.weight(.medium))
                    Text(category.summary)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    if let note = category.note {
                        Label(note, systemImage: category.needsAdmin ? "lock.fill" : "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(category.safety == .review ? Color.orange : Color.secondary)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 12)

                trailing(scan: scan, size: size)

                Button {
                    withAnimation(.snappy) { isExpanded.toggle() }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!hasItems)
                .opacity(hasItems ? 1 : 0.3)
                .help(isExpanded ? "Hide items" : "Show items")
            }
            .padding(.vertical, 8)
            .opacity(model.isSelected(category) || !hasItems ? 1 : 0.6)

            if isExpanded, let scan {
                ItemList(category: category, scan: scan)
                    .padding(.leading, 76)
                    .padding(.bottom, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    @ViewBuilder
    private func trailing(scan: CategoryScan?, size: Int64) -> some View {
        if scan == nil {
            if model.phase == .scanning {
                ProgressView().controlSize(.small)
            } else {
                Text("—").foregroundStyle(.tertiary)
            }
        } else if let app = scan?.blockedBy, scan?.items.isEmpty == false {
            Label("Quit \(app) to clean", systemImage: "xmark.octagon")
                .font(.callout)
                .foregroundStyle(.secondary)
                .help("\(app) is using this data. Quit it, then scan again.")
        } else if scan?.isInaccessible == true && scan?.items.isEmpty == true {
            Label("No access", systemImage: "lock.fill")
                .font(.callout)
                .foregroundStyle(.secondary)
        } else if size == 0 {
            Text("Clean")
                .font(.callout)
                .foregroundStyle(.tertiary)
        } else {
            Text(ByteFormat.string(size))
                .font(.body.weight(.medium))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
    }
}

private struct ItemList: View {
    @Environment(AppModel.self) private var model
    let category: CleanupCategory
    let scan: CategoryScan
    @State private var showAll = false

    private let previewLimit = 8

    var body: some View {
        let items = showAll ? scan.items : Array(scan.items.prefix(previewLimit))

        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { item in
                HStack(spacing: 10) {
                    Toggle("", isOn: Binding(
                        get: { !model.excludedItems.contains(item.url) },
                        set: { model.setIncluded(item, $0) }
                    ))
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    .controlSize(.small)

                    Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                        .resizable()
                        .frame(width: 16, height: 16)

                    Text(item.name)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer()

                    if let date = item.lastModified {
                        Text(date.formatted(.relative(presentation: .named)))
                            .foregroundStyle(.tertiary)
                    }

                    Text(ByteFormat.string(item.size))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 70, alignment: .trailing)

                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([item.url])
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .buttonStyle(.borderless)
                    .help("Show in Finder")
                }
                .font(.callout)
                .padding(.vertical, 4)
            }

            HStack(spacing: 12) {
                if scan.items.count > previewLimit {
                    Button(showAll ? "Show fewer" : "Show all \(scan.items.count) items") {
                        withAnimation(.snappy) { showAll.toggle() }
                    }
                    .buttonStyle(.link)
                }
                if scan.skippedRecentCount > 0 {
                    Text("\(scan.skippedRecentCount) recently used \(scan.skippedRecentCount == 1 ? "item" : "items") skipped")
                        .foregroundStyle(.tertiary)
                }
            }
            .font(.callout)
            .padding(.top, 4)
        }
    }
}

private struct CleanResultSheet: View {
    let result: CleanResult
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: result.failures.isEmpty ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(result.failures.isEmpty ? Color.green : Color.orange)
                .symbolEffect(.bounce, value: result.date)

            VStack(spacing: 6) {
                let trashed = result.removedBytes - result.freedBytes
                Text(trashed > 0 ? "Cleaned" : "Space freed")
                    .font(.title2.weight(.semibold))
                SizeText(bytes: result.removedBytes, size: 34)
                Text(trashed == 0
                     ? "\(result.removedCount) items removed."
                     : result.freedBytes == 0
                        ? "Moved to the Trash. Empty the Trash to reclaim this space."
                        : "\(ByteFormat.string(result.freedBytes)) freed now. Empty the Trash to reclaim the other \(ByteFormat.string(trashed)).")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if !result.failures.isEmpty {
                DisclosureGroup("\(result.failures.count) items couldn't be removed") {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(result.failures) { failure in
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(failure.url.lastPathComponent).font(.callout.weight(.medium))
                                    Text(failure.reason).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 140)
                }
            }

            HStack {
                if result.removedBytes > result.freedBytes {
                    Button("Open Trash") {
                        NSWorkspace.shared.open(CleanupCatalog.home.appendingPathComponent(".Trash"))
                    }
                }
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 400)
    }
}
