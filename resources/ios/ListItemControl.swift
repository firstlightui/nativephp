import SwiftUI
import UIKit

enum FirstlightListItemLeadingType: String {
    case none = ""
    case icon
    case avatar
    case monogram
    case label

    init(wireValue: String) {
        self = Self(rawValue: wireValue) ?? .none
    }
}

enum FirstlightListItemTrailingType: String {
    case none = ""
    case icon
    case text
    case status

    init(wireValue: String) {
        self = Self(rawValue: wireValue) ?? .none
    }
}

func firstlightListItemAccessibilityLabel(
    headline: String,
    supporting: String,
    explicit: String
) -> String {
    guard explicit.isEmpty else { return explicit }

    return [headline, supporting]
        .filter { !$0.isEmpty }
        .joined(separator: ", ")
}

struct FirstlightListItemControl: View {
    let configuration: ListItemRendererConfiguration
    let tokens: NativeUITokens
    let onPress: () -> Void
    var onAction: (Int) -> Void = { _ in }
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hintActive = false

    private var stackedStatus: Bool {
        configuration.trailingType == .status && dynamicTypeSize.isAccessibilitySize
    }

    let leadingContentIsDecorative = true
    let trailingContentIsDecorative = true
    let minimumTarget: CGFloat = 44

    var body: some View {
        Button(action: onPress) {
            HStack(spacing: 16) {
                leadingContent

                VStack(alignment: .leading, spacing: 2) {
                    Text(configuration.headline)
                        .font(.body)
                        .foregroundStyle(configuration.state == "provisional" ? tokens.onSurfaceVariant : tokens.onSurface)
                        .strikethrough(configuration.state == "pending-removal")
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if !configuration.supporting.isEmpty {
                        Text(configuration.supporting)
                            .font(.subheadline)
                            .strikethrough(configuration.state == "pending-removal")
                            .foregroundStyle(tokens.onSurfaceVariant)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if stackedStatus {
                        trailingContent.padding(.top, 4)
                    }
                }

                if !stackedStatus { trailingContent }
                if configuration.navigates { disclosureIndicator }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: minimumTarget, alignment: .leading)
            .modifier(ListItemSwipeHint(active: $hintActive, configuration: configuration, tokens: tokens))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onAppear { hintActive = !reduceMotion && !configuration.hintActions.isEmpty }
        .onDisappear { hintActive = false }
        .onChange(of: reduceMotion) { _, _ in hintActive = false }
        .onChange(of: configuration.swipeHint && configuration.isEnabled) { _, _ in hintActive = false }
        .onChange(of: configuration.leadingActions) { _, _ in hintActive = false }
        .onChange(of: configuration.trailingActions) { _, _ in hintActive = false }
        .disabled(!configuration.isEnabled)
        .opacity(configuration.disabled ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(configuration.resolvedAccessibilityLabel))
        .accessibilityValue(Text(configuration.state == "normal" ? "" : configuration.stateLabel))
        .accessibilityHint(Text(configuration.accessibilityHint))
        .modifier(FirstlightListItemContextMenu(
            items: configuration.hasContextMenu ? configuration.contextMenu : [],
            onAction: { callbackID in
                guard configuration.actionEvent(callbackID: callbackID) != nil else { return }
                onAction(callbackID)
            }
        ))
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            actionButtons(configuration.leadingActions)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            actionButtons(configuration.trailingActions)
        }
    }

    @ViewBuilder
    private func actionButtons(_ actions: [ListItemSwipeAction]) -> some View {
        if configuration.isEnabled {
            ForEach(Array(actions.enumerated()), id: \.offset) { _, action in
                // A SwiftUI destructive-role swipe button can dismiss the row
                // optimistically. Only PHP may remove it (possibly after confirmation).
                Button {
                    guard configuration.actionEvent(callbackID: action.cb) != nil else { return }
                    onAction(action.cb)
                } label: {
                    if action.icon.isEmpty {
                        Text(action.label)
                    } else {
                        Label { Text(action.label) } icon: { NativeIcon.image(action.icon) }
                    }
                }
                .tint(action.role == "destructive" ? tokens.destructive : tokens.primary)
                .accessibilityLabel(Text(action.label))
            }
        }
    }

    @ViewBuilder
    private var leadingContent: some View {
        switch configuration.leadingType {
        case .none:
            EmptyView()
        case .label:
            Text(configuration.leadingValue)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tokens.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        case .icon:
            NativeIconView(configuration.leadingValue, pointSize: 20, relativeTo: .title3)
                .font(.title3.weight(.medium))
                .foregroundStyle(firstlightListItemIconColor(
                    explicit: configuration.leadingIconColor, tone: configuration.leadingIconTone,
                    tokens: tokens, warningColors: configuration.warningColors,
                    isDark: colorScheme == .dark, fallback: tokens.primary
                ))
                .frame(width: 40, height: 40)
                .accessibilityHidden(true)
        case .avatar:
            AsyncImage(url: URL(string: configuration.leadingValue)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Circle().fill(tokens.surfaceVariant)
            }
            .frame(width: 40, height: 40)
            .clipShape(Circle())
            .accessibilityHidden(true)
        case .monogram:
            ZStack {
                Circle().fill(tokens.primary)
                // A fixed size: the circle keeps its 40-point slot so trailing metadata stays reserved, and
                // initials that grew with Dynamic Type would only truncate to an ellipsis inside it.
                Text(configuration.leadingValue.uppercased())
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(tokens.onPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 40, height: 40)
            .accessibilityHidden(true)
        }
    }

    /// The system disclosure indicator that UIKit and SwiftUI navigation rows draw.
    private var disclosureIndicator: some View {
        Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color(uiColor: .tertiaryLabel))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var trailingContent: some View {
        switch configuration.trailingType {
        case .none:
            EmptyView()
        case .status:
            FirstlightStatusLabelControl(
                label: configuration.trailingValue,
                tokens: .from(theme: tokens, tone: configuration.statusTone,
                    traits: UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light),
                    warningColors: configuration.warningColors),
                accessibilityLabel: configuration.trailingValue,
                accessibilityHint: ""
            )
            .accessibilityHidden(true)
        case .icon:
            NativeIconView(configuration.trailingValue, pointSize: 17, relativeTo: .body)
                .font(.body.weight(.semibold))
                .foregroundStyle(firstlightListItemIconColor(
                    explicit: configuration.trailingIconColor, tone: configuration.trailingIconTone,
                    tokens: tokens, warningColors: configuration.warningColors,
                    isDark: colorScheme == .dark, fallback: tokens.onSurfaceVariant
                ))
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
        case .text:
            Text(configuration.trailingValue)
                .font(.subheadline)
                .foregroundStyle(tokens.onSurfaceVariant)
                .multilineTextAlignment(.trailing)
                .accessibilityHidden(true)
        }
    }
}

// SwiftUI doesn't expose the system drawer's position. Slide only the button
// label, keeping the real hit target and swipe actions in place.
private struct ListItemSwipeHint: ViewModifier {
    @Binding var active: Bool
    let configuration: ListItemRendererConfiguration
    let tokens: NativeUITokens
    @State private var distance: CGFloat = 0
    @State private var revealed = false
    @State private var preview: (edge: HorizontalEdge, action: ListItemSwipeAction)?

    func body(content: Content) -> some View {
        if active {
            let leading = preview?.edge == .leading
            let displacement = leading ? distance : -distance
            content
                .onGeometryChange(for: CGFloat.self) { min(64, $0.size.width / 4) } action: { distance = $0 }
                .overlay(alignment: leading ? .leading : .trailing) {
                    if let action = preview?.action {
                        let destructive = action.role == "destructive"
                        Group {
                            if action.icon.isEmpty {
                                Text(action.label).font(.caption).lineLimit(1).minimumScaleFactor(0.75)
                            } else {
                                NativeIcon.image(action.icon).font(.title3)
                            }
                        }
                        .foregroundStyle(destructive ? tokens.onDestructive : tokens.onPrimary)
                        .frame(width: distance)
                        .frame(maxHeight: .infinity)
                        .background(destructive ? tokens.destructive : tokens.primary)
                        .offset(x: -displacement)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
                .offset(x: revealed ? displacement : 0)
                .clipped()
                .contentShape(Rectangle())
                .gesture(HintTouchObserver(active: $active))
                .onDisappear {
                    revealed = false
                    preview = nil
                }
                .task {
                    do {
                        try await Task.sleep(for: .milliseconds(400))
                        for item in configuration.hintActions {
                            preview = item
                            withAnimation(.easeInOut(duration: 0.22)) { revealed = true }
                            try await Task.sleep(for: .milliseconds(380))
                            withAnimation(.easeInOut(duration: 0.22)) { revealed = false }
                            try await Task.sleep(for: .milliseconds(220))
                        }
                        active = false
                    } catch { /* Touch or disappearance removed the preview. */ }
                }
        } else {
            content
        }
    }
}

// Never recognize a gesture: the List must be able to start a real swipe
// from the very touch that interrupted the animation.
private struct HintTouchObserver: UIGestureRecognizerRepresentable {
    @Binding var active: Bool

    final class Observer: UIGestureRecognizer {
        var cancelHint: (() -> Void)?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            state = .failed
            cancelHint?()
        }
    }

    func makeUIGestureRecognizer(context: Context) -> Observer {
        let observer = Observer()
        observer.cancelHint = { active = false }
        return observer
    }
}

/// Presents published menu items through the system context menu and
/// mirrors enabled items as VoiceOver actions, so no long press is required.
struct FirstlightListItemContextMenu: ViewModifier {
    let items: [ListItemMenuItem]
    let onAction: (Int) -> Void

    func body(content: Content) -> some View {
        if items.isEmpty {
            content
        } else {
            content
                .contextMenu {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        // A context menu destructive role only styles the item;
                        // PHP still owns confirmation and removal.
                        Button(role: item.role == "destructive" ? .destructive : nil) {
                            if item.isEnabled { onAction(item.cb) }
                        } label: {
                            if item.icon.isEmpty {
                                Text(item.label)
                            } else {
                                Label { Text(item.label) } icon: { NativeIcon.image(item.icon) }
                            }
                        }
                        .disabled(!item.isEnabled)
                    }
                }
                .accessibilityActions {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        if item.isEnabled {
                            Button(item.label) { onAction(item.cb) }
                        }
                    }
                }
        }
    }
}

func firstlightListItemIconColor(
    explicit: String, tone: String, tokens: NativeUITokens,
    warningColors: FirstlightWarningColors, isDark: Bool, fallback: Color
) -> Color {
    if explicit.hasPrefix("#") {
        var digits = String(explicit.dropFirst())
        if digits.count == 3 { digits = digits.map { "\($0)\($0)" }.joined() }
        if [6, 8].contains(digits.count), let value = UInt64(digits, radix: 16) {
            return Color(.sRGB,
                red: Double((value >> 16) & 255) / 255,
                green: Double((value >> 8) & 255) / 255,
                blue: Double(value & 255) / 255,
                opacity: digits.count == 8 ? Double((value >> 24) & 255) / 255 : 1)
        }
    }
    return switch tone {
    case "neutral": tokens.onSurfaceVariant
    case "info": tokens.primary
    case "success": tokens.success
    case "warning": warningColors.resolve(isDark: isDark).background
    case "danger": tokens.destructive
    default: fallback
    }
}
