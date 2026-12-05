import SwiftUI

// MARK: - Semantic Metric Colors

extension ThermalLevel {
    var tintColor: Color {
        switch self {
        case .nominal: return .green
        case .fair: return .yellow
        case .serious: return .orange
        case .critical: return .red
        }
    }
}

enum MetricTint {
    static func cpu(_ usage: Double) -> Color {
        switch usage {
        case ..<0.60: return .blue
        case ..<0.85: return .orange
        default: return .red
        }
    }

    static func memory(_ usage: Double) -> Color {
        switch usage {
        case ..<0.75: return .indigo
        case ..<0.90: return .orange
        default: return .red
        }
    }

    static func storage(_ usage: Double) -> Color {
        switch usage {
        case ..<0.80: return .cyan
        case ..<0.92: return .orange
        default: return .red
        }
    }

    static func core(_ kind: CoreKind) -> Color {
        switch kind {
        case .performance: return .indigo
        case .efficiency: return .teal
        case .standard: return .blue
        }
    }
}

// MARK: - Native Apple Card Container

struct AppleCard<Content: View>: View {
    let padding: CGFloat
    @ViewBuilder let content: () -> Content

    init(padding: CGFloat = 16, @ViewBuilder content: @escaping () -> Content) {
        self.padding = padding
        self.content = content
    }

    var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
    }
}

// MARK: - Card Header

struct CardHeaderView: View {
    let icon: String
    let iconColor: Color
    let title: String
    var trailingText: String? = nil
    var showChevron: Bool = true

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(iconColor)
                .frame(width: 24, height: 24)
                .background(iconColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if let trailingText {
                Text(trailingText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if showChevron {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

// MARK: - Circular Ring Gauge

struct CircularRingGauge: View {
    let progress: Double
    let tint: Color
    let lineWidth: CGFloat
    let size: CGFloat
    let centerText: String
    var caption: String? = nil

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.16), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: CGFloat(min(max(progress, 0), 1)))
                .stroke(
                    tint,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.35), value: progress)

            VStack(spacing: 1) {
                Text(centerText)
                    .font(.system(size: size * 0.22, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)

                if let caption {
                    Text(caption)
                        .font(.system(size: max(9, size * 0.11), weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 6)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Segmented Capacity Bar (iOS Settings Storage Style)

struct CapacitySegment: Identifiable {
    let id: String
    let value: Double
    let color: Color
}

struct SegmentedCapacityBar: View {
    let segments: [CapacitySegment]
    let total: Double
    var height: CGFloat = 12

    var body: some View {
        GeometryReader { proxy in
            let safeTotal = max(total, 1)
            let availableWidth = proxy.size.width

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color(.tertiarySystemFill))

                HStack(spacing: 1.5) {
                    ForEach(segments) { segment in
                        let ratio = min(max(segment.value / safeTotal, 0), 1)
                        let segWidth = max(ratio > 0.004 ? 3 : 0, availableWidth * ratio)
                        if segWidth > 0 {
                            Rectangle()
                                .fill(segment.color)
                                .frame(width: segWidth)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .clipShape(Capsule(style: .continuous))
            }
        }
        .frame(height: height)
        .animation(.easeInOut(duration: 0.35), value: segments.map(\.value))
    }
}

// MARK: - Settings-Style Key-Value Row

struct KeyValueRow: View {
    let label: String
    let value: String
    var dotColor: Color? = nil
    var isMonospaced: Bool = true

    var body: some View {
        HStack(spacing: 10) {
            if let dotColor {
                Circle()
                    .fill(dotColor)
                    .frame(width: 8, height: 8)
            }

            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer(minLength: 8)

            Group {
                if isMonospaced {
                    Text(value)
                        .monospacedDigit()
                } else {
                    Text(value)
                }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.primary)
            .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 3)
    }
}

// MARK: - Section Title

struct DashboardSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .padding(.horizontal, 4)
            .padding(.top, 6)
    }
}
