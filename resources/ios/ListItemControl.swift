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
    @State private var reveal: CGFloat = 0

    private var stackedStatus: Bool {
        configuration.trailingType == .status && dynamicTypeSize.isAccessibilitySize
    }

    let leadingContentIsDecorative = true
    let trailingContentIsDecorative = true
    let minimumTarget: CGFloat = 44

    var body: some View {
        Button {
            if reveal == 0 { onPress() }
            else { withAnimation(reduceMotion ? nil : .snappy) { reveal = 0 } }
        } label: {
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
        .modifier(ListItemDrawer(configuration: configuration, tokens: tokens, reveal: $reveal, onAction: onAction))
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

private struct SwipeLabel: View {
    let action: ListItemSwipeAction
    let tokens: NativeUITokens
    var collapse: CGFloat = 0

    var body: some View {
        let destructive = action.role == "destructive"
        HStack(spacing: 4) {
            if !action.icon.isEmpty { NativeIcon.image(action.icon) }
            Text(action.label)
        }
        .font(.subheadline.weight(.medium))
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .opacity(max(0, 1 - 6 * collapse))
        .foregroundStyle(destructive ? tokens.onDestructive : tokens.onPrimary)
        .background(destructive ? tokens.destructive : tokens.primary, in: RoundedRectangle(cornerRadius: 13))
    }
}

private struct ListItemDrawer: ViewModifier {
    let configuration: ListItemRendererConfiguration
    let tokens: NativeUITokens
    @Binding var reveal: CGFloat
    let onAction: (Int) -> Void
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var width: CGFloat = 0
    @State private var origin: CGFloat?

    private var sign: CGFloat { direction == .rightToLeft ? -1 : 1 }
    private var actions: [ListItemSwipeAction] {
        reveal > 0 ? configuration.leadingActions : configuration.trailingActions
    }

    private func restingWidth(_ count: Int) -> CGFloat {
        min(max(0, width - 44), CGFloat(count) * 88 + 8, width * 0.68)
    }

    func body(content: Content) -> some View {
        let available = configuration.leadingActions + configuration.trailingActions
        if configuration.isEnabled && !available.isEmpty {
            content
                .accessibilityActions {
                    ForEach(Array(available.enumerated()), id: \.offset) { _, action in
                        Button(action.label) { perform(action.cb) }
                    }
                }
                .offset(x: sign * reveal)
                .overlay(alignment: reveal > 0 ? .leading : .trailing) {
                    if reveal != 0 {
                        buttons
                            .allowsHitTesting(origin == nil)
                            .accessibilityHidden(true)
                    }
                }
                .clipped()
                .contentShape(Rectangle())
                .gesture(RowPan(onPan: pan))
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0; reset() }
                .onChange(of: configuration) { _, _ in reset() }
                .onDisappear { reset() }
        } else {
            content
        }
    }

    @ViewBuilder private var buttons: some View {
        let count = CGFloat(max(1, actions.count))
        let rest = restingWidth(actions.count)
        let slot = max(52, (rest - 8) / count)
        let distance = abs(reveal)
        // As the first action stretches, tuck its neighbours underneath it.
        let progress = min(1, max(0, distance - rest) / max(1, width * ListItemRendererConfiguration.fullSwipeFraction - rest))
        let expansion = max(0, distance - rest) + progress * (rest - 8 - slot)
        let edge: Alignment = reveal > 0 ? .leading : .trailing
        let items = Array(actions.enumerated())
        let strip = HStack(spacing: 8 * (1 - progress)) {
            ForEach(reveal > 0 ? items : items.reversed(), id: \.offset) { index, action in
                Button { perform(action.cb) } label: {
                    SwipeLabel(action: action, tokens: tokens, collapse: index == 0 ? 0 : progress)
                        .frame(width: index == 0 ? max(44, slot - 8 + expansion) : slot - 8)
                }
                .buttonStyle(.plain)
                .frame(width: index == 0 ? nil : (slot - 8) * (1 - progress))
                .clipShape(RoundedRectangle(cornerRadius: 13))
                .opacity(index == 0 ? 1 : 1 - progress)
            }
        }.padding(.horizontal, 8)
        if slot * count + 8 > rest + 0.5 && origin == nil {
            ScrollView(.horizontal) { strip }.defaultScrollAnchor(reveal > 0 ? .leading : .trailing)
                .frame(width: distance, height: 44)
        } else {
            strip.fixedSize().frame(width: distance, alignment: edge).clipped().contentShape(Rectangle())
        }
    }

    private func reset() {
        origin = nil
        reveal = 0
    }

    private func perform(_ callback: Int) {
        guard configuration.actionEvent(callbackID: callback) != nil else { return }
        reset()
        onAction(callback)
    }

    private func pan(_ state: UIGestureRecognizer.State, translation: CGFloat) {
        if state == .began { origin = reveal }
        guard let start = origin else { return }
        let raw = start + translation * sign
        let distance = start > 0 ? max(0, raw) : start < 0 ? min(0, raw) : raw
        let side = distance > 0 ? configuration.leadingActions : configuration.trailingActions
        let rest = restingWidth(side.count)
        let limit = start == 0 && side.first?.full_swipe == true ? width : rest
        reveal = side.isEmpty ? 0 : min(limit, max(-limit, distance))
        if state == .ended {
            origin = nil
            if let callback = configuration.fullSwipeCallback(distance: reveal, width: width, origin: start) {
                perform(callback)
            } else {
                withAnimation(reduceMotion ? nil : .snappy) {
                    reveal = abs(reveal) < min(48, rest / 2) ? 0 : (reveal > 0 ? rest : -rest)
                }
            }
        } else if state == .cancelled || state == .failed {
            reset()
        }
    }
}

// Reject vertical drags before recognition so List keeps its scroll gesture.
private struct RowPan: UIGestureRecognizerRepresentable {
    let onPan: (UIGestureRecognizer.State, CGFloat) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            // Reserve the leading edge even when UIKit handles Back via content pop.
            guard let navigation = navigationController(of: gesture.view),
                  navigation.viewControllers.count > 1, let view = navigation.viewIfLoaded else { return true }
            let x = touch.location(in: view).x
            let leading = view.effectiveUserInterfaceLayoutDirection == .rightToLeft
                ? view.bounds.maxX - x : x - view.bounds.minX
            return leading > 20
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: nil)
            return abs(velocity.x) > abs(velocity.y)
        }

        // Let the system edge swipe win, but keep in-row drags ahead of content pop.
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRequireFailureOf other: UIGestureRecognizer) -> Bool {
            other === navigationController(of: gesture.view)?.interactivePopGestureRecognizer
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard #available(iOS 26.0, *) else { return false }
            return other === navigationController(of: gesture.view)?.interactiveContentPopGestureRecognizer
        }

        private func navigationController(of view: UIView?) -> UINavigationController? {
            var responder: UIResponder? = view
            while let current = responder {
                if let navigation = current as? UINavigationController { return navigation }
                responder = current.next
            }
            return nil
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        onPan(recognizer.state, recognizer.translation(in: nil).x)
    }
}

// Slide only the label. The hint never enters the interactive drawer's state.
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
                        SwipeLabel(action: action, tokens: tokens)
                            .frame(width: max(0, distance - 8))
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
