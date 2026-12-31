import SwiftUI

struct SkeletonControl: View {
    let lines: Int
    let animated: Bool
    let label: String
    let color: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @ScaledMetric private var lineHeight: CGFloat = 12

    var body: some View {
        Group {
            if animated && !reduceMotion {
                bars.phaseAnimator([false, true]) { content, dimmed in
                    content.opacity(dimmed ? 0.5 : 1)
                } animation: { _ in .easeInOut(duration: 0.9) }
            } else {
                bars
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .allowsHitTesting(false)
    }

    private var bars: some View {
        VStack(spacing: lineHeight * 0.75) {
            ForEach(0..<lines, id: \.self) { index in
                GeometryReader { bounds in
                    let short = lines > 1 && index == lines - 1
                    RoundedRectangle(cornerRadius: lineHeight / 3, style: .continuous)
                        .fill(color.opacity(contrast == .increased ? 0.34 : 0.2))
                        .frame(width: bounds.size.width * (short ? 0.62 : 1))
                }
                .frame(height: lineHeight)
            }
        }
    }
}
