import SwiftUI

struct SkeletonRenderer: View {
    let node: NativeUINode
    @ObservedObject private var theme = NativeUITheme.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        SkeletonControl(
            lines: min(6, max(1, node.props.getInt("lines", default: 3))),
            animated: node.props.getBool("animated", default: true),
            label: node.props.getString("a11y_label"),
            color: theme.resolve(for: scheme).onSurface
        )
    }
}
