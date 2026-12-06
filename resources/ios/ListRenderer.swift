import SwiftUI

/// iOS renderer for `firstlight.list`. Mobile UI's List draws it; this adds
/// `content_inset_bottom` as a bottom content margin, so rows still scroll
/// under a floating action and the end of the list stops above it. Padding
/// outside the list would stop the viewport above the action instead,
/// slicing whichever row sat at that edge.
struct FirstlightListRenderer: View {
    let node: NativeUINode

    var body: some View {
        NativeUIListRenderer(node: node)
            .contentMargins(.bottom, firstlightListBottomInset(node), for: .scrollContent)
    }
}

/// The space the list keeps after its last row, in points: never negative.
func firstlightListBottomInset(_ node: NativeUINode) -> CGFloat {
    CGFloat(max(0, node.props.getFloat("content_inset_bottom")))
}
