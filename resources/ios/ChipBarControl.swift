import SwiftUI

/// When and how far a Chip Bar peeks: a short slide toward the chips that
/// are off screen and back, so people notice the row scrolls.
@MainActor
enum ChipBarPeek {
    static let maximumDistance: CGFloat = 48
    /// Less than this would read as a glitch rather than a hint.
    static let minimumDistance: CGFloat = 8
    static let delay: Duration = .milliseconds(600)
    static let travel: Double = 0.35
    static let hold: Duration = .milliseconds(150)

    private static var peekedTokens: Set<String> = []

    /// Claims the token for this process, so a bar drawn again for the same
    /// opening, after a republish or a rebuilt view, does not peek twice.
    static func claim(_ token: String) -> Bool {
        guard !token.isEmpty else { return false }

        return peekedTokens.insert(token).inserted
    }

    /// How far to slide, or nil to stay still. Reduced motion and assistive
    /// technology skip the peek entirely rather than jumping, as does a
    /// touch, since the person has found the row already.
    static func distance(
        remaining: CGFloat,
        reduceMotion: Bool,
        assistiveTechnology: Bool,
        touched: Bool
    ) -> CGFloat? {
        guard !reduceMotion, !assistiveTechnology, !touched else { return nil }

        let distance = min(maximumDistance, remaining)

        return distance >= minimumDistance ? distance : nil
    }
}

private struct ChipBarGeometry: Equatable {
    let offset: CGFloat
    let overflow: CGFloat
}

/// One horizontally scrolling row of chips that names itself to VoiceOver
/// and, for each new `peekToken`, peeks once.
struct FirstlightChipBar<Content: View>: View {
    let accessibilityLabel: String
    let peekToken: String
    @ViewBuilder var content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    @State private var position = ScrollPosition(edge: .leading)
    @State private var geometry = ChipBarGeometry(offset: 0, overflow: 0)
    @State private var touched = false

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) { content() }
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: ChipBarGeometry.self) { scroll in
            ChipBarGeometry(
                offset: scroll.contentOffset.x,
                overflow: max(0, scroll.contentSize.width - scroll.containerSize.width)
            )
        } action: { _, next in
            geometry = next
        }
        // A finger on the row stops the peek where it is and cancels the
        // return, so the peek never undoes a scroll.
        .onScrollPhaseChange { _, phase in
            if phase == .tracking || phase == .interacting { touched = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel)
        .task(id: peekToken) { await peek() }
    }

    private func peek() async {
        touched = false
        guard ChipBarPeek.claim(peekToken) else { return }

        try? await Task.sleep(for: ChipBarPeek.delay)
        let start = geometry.offset
        guard !Task.isCancelled, let distance = ChipBarPeek.distance(
            remaining: geometry.overflow - start,
            reduceMotion: reduceMotion,
            assistiveTechnology: voiceOver || switchControl,
            touched: touched
        ) else { return }

        withAnimation(.easeInOut(duration: ChipBarPeek.travel)) {
            position.scrollTo(x: start + distance)
        }
        try? await Task.sleep(for: .seconds(ChipBarPeek.travel) + ChipBarPeek.hold)
        guard !Task.isCancelled, !touched else { return }

        withAnimation(.easeInOut(duration: ChipBarPeek.travel)) {
            position.scrollTo(x: start)
        }
    }
}
