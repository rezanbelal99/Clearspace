import AppKit
import SwiftUI

extension CategoryTint {
    var color: Color {
        switch self {
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        case .orange: .orange
        case .teal: .teal
        case .green: .green
        case .gray: .gray
        }
    }
}

enum Theme {
    static let cardRadius: CGFloat = 14
    static let cardPadding: CGFloat = 20
    static let pagePadding: CGFloat = 28
    static let reclaimable = Color.orange
    static let used = Color.accentColor

    static func usageColor(_ usedFraction: Double) -> Color {
        switch usedFraction {
        case ..<0.80: .accentColor
        case ..<0.92: .orange
        default: .red
        }
    }
}

/// The rounded, gradient-filled symbol tile used across macOS System Settings.
struct IconTile: View {
    let symbol: String
    let tint: Color
    var size: CGFloat = 28

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(tint.gradient)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolRenderingMode(.hierarchical)
            }
            .shadow(color: tint.opacity(0.25), radius: 1.5, y: 0.5)
            .accessibilityHidden(true)
    }
}

/// A quiet grouped surface, matching the inset groups in System Settings.
struct Card<Content: View>: View {
    var padding: CGFloat = Theme.cardPadding
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            }
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06))
            }
    }
}

/// A size rendered with a large rounded figure and a smaller unit, e.g. "12.4 GB".
struct SizeText: View {
    let bytes: Int64
    var size: CGFloat = 34
    var weight: Font.Weight = .semibold

    var body: some View {
        let parts = ByteFormat.parts(bytes)
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(parts.value)
                .font(.system(size: size, weight: weight, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(parts.unit)
                .font(.system(size: size * 0.5, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ByteFormat.string(bytes))
    }
}

struct Eyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
    }
}
