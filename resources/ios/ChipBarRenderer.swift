import SwiftUI

/// `firstlight.chip-bar`: its Select and Date Picker children, which PHP has
/// already made chips, in one row that scrolls and peeks.
struct ChipBarRenderer: View {
    let node: NativeUINode

    var body: some View {
        FirstlightChipBar(
            accessibilityLabel: node.props.getString("a11y_label"),
            peekToken: node.props.getString("peek")
        ) {
            ForEach(node.children) { child in
                NodeView(node: child).equatable()
            }
        }
    }
}
