import SwiftUI

/// A segmented capacity bar in the style of System Settings > General > Storage.
struct StorageBar: View {
    let snapshot: VolumeSnapshot
    let reclaimable: Int64
    var height: CGFloat = 22

    private var total: Double { max(Double(snapshot.total), 1) }
    private var reclaimableClamped: Int64 { min(reclaimable, snapshot.used) }
    private var otherUsed: Double { Double(snapshot.used - reclaimableClamped) / total }
    private var reclaimableFraction: Double { Double(reclaimableClamped) / total }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            HStack(spacing: 2) {
                segment(Theme.usageColor(snapshot.usedFraction), width: width * otherUsed)
                if reclaimableFraction > 0.002 {
                    segment(Theme.reclaimable, width: max(width * reclaimableFraction, 3))
                }
                Spacer(minLength: 0)
            }
            .frame(width: width, height: height, alignment: .leading)
            .background(Color.primary.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: height * 0.32, style: .continuous))
        }
        .frame(height: height)
        .animation(.smooth(duration: 0.5), value: reclaimable)
        .animation(.smooth(duration: 0.5), value: snapshot)
        .accessibilityElement()
        .accessibilityLabel("Storage")
        .accessibilityValue("\(ByteFormat.string(snapshot.used)) used of \(ByteFormat.string(snapshot.total))")
    }

    private func segment(_ color: Color, width: CGFloat) -> some View {
        Rectangle()
            .fill(color.gradient)
            .frame(width: max(width, 0))
    }
}

struct LegendDot: View {
    let color: Color
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).foregroundStyle(.secondary)
            Text(value).monospacedDigit()
        }
        .font(.callout)
    }
}

/// Circular gauge for the compact menu bar panel.
struct StorageRing: View {
    let fraction: Double
    var lineWidth: CGFloat = 7
    var tint: Color = .accentColor

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(tint.gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .animation(.smooth(duration: 0.6), value: fraction)
    }
}
