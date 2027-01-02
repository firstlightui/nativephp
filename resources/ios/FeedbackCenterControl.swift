import SwiftUI

struct FeedbackCorner: View {
    let center: NativeUINode
    let item: FeedbackCenterItemConfiguration
    let pending: Int
    let expanded: Bool
    let open: () -> Void
    let action: () -> Void
    let dismiss: () -> Void
    let focused: (Bool) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var buttonFocused: Bool
    @State private var progress: CGFloat = 0

    private var title: String {
        item.isProblem ? center.props.getString("problem_label", default: "Problem")
            : center.props.getString("done_label", default: "Done")
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if expanded {
                ViewThatFits(in: .vertical) {
                    card.fixedSize(horizontal: false, vertical: true)
                    ScrollView { card }
                }
                .frame(maxWidth: .infinity)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
                .accessibilityAction(.escape, dismiss)
                // Align the card corner with the centre of the 44-point button.
                .padding([.top, .horizontal], 22)
                .transition(.opacity)
            }

            Button(action: expanded ? dismiss : open) {
                mark
                    .overlay(alignment: .topTrailing) {
                        if pending > 0 {
                            Text(String(pending))
                                .font(.system(size: 11, weight: .bold))
                                .padding(.horizontal, 3).frame(minWidth: 17, minHeight: 17)
                                .background(.background, in: Capsule())
                                .offset(x: 5, y: -5)
                        }
                    }
                    .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
                    .accessibilityHidden(true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("\(title). \(item.message)"))
            .accessibilityHint(Text(center.props.getString("show_hint", default: "Show message")))
            .accessibilityHidden(expanded)
            .accessibilityFocused($buttonFocused)
            .onChange(of: buttonFocused) { _, value in focused(value) }
        }
        .frame(maxWidth: expanded ? .infinity : nil, alignment: .topTrailing)
        .animation(.easeOut(duration: 0.15), value: expanded)
    }

    private var mark: some View {
        let color = item.isProblem ? Color(red: 0.76, green: 0.23, blue: 0.18)
            : Color(red: 0.06, green: 0.49, blue: 0.34)
        return ZStack {
            Circle().fill(color)
            if item.isProblem {
                Image(systemName: "exclamationmark").font(.system(size: 18, weight: .bold))
                if !reduceMotion {
                    Circle().stroke(color, lineWidth: 2)
                        .scaleEffect(1 + progress * 0.4).opacity(1 - progress)
                }
            } else {
                Path { path in
                    path.move(to: CGPoint(x: 8, y: 15))
                    path.addLine(to: CGPoint(x: 13, y: 20))
                    path.addLine(to: CGPoint(x: 22, y: 10))
                }
                .trim(from: 0, to: reduceMotion ? 1 : progress)
                .stroke(style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
            }
        }
        .foregroundStyle(.white).frame(width: 30, height: 30)
        .id(item.isProblem)
        .onAppear {
            progress = 0
            withAnimation(reduceMotion ? nil : item.isProblem
                ? .easeOut(duration: 1.4).repeatCount(2, autoreverses: false)
                : .easeOut(duration: 0.45)) { progress = 1 }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline).padding(.trailing, 20)
            Text(item.message).frame(maxWidth: .infinity, alignment: .leading)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { controls }.fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .trailing) { controls }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(16)
    }

    @ViewBuilder private var controls: some View {
        if let label = item.actionLabel {
            Button(action: action) { Text(label).bold().frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
        }
        Button(action: dismiss) {
            Text(center.props.getString("close_label", default: "Close"))
                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
    }
}

enum FeedbackCenterFocusedControl: Hashable {
    case action
    case dismiss
}

enum FeedbackCenterMotionStyle: Equatable {
    case opacityOnly
    case moveAndFade
}

enum FeedbackCenterPresentation {
    static func motionStyle(reduceMotion: Bool) -> FeedbackCenterMotionStyle {
        reduceMotion ? .opacityOnly : .moveAndFade
    }

    static func transition(reduceMotion: Bool, edge: Edge) -> AnyTransition {
        switch motionStyle(reduceMotion: reduceMotion) {
        case .opacityOnly:
            .opacity
        case .moveAndFade:
            .move(edge: edge).combined(with: .opacity)
        }
    }
}

struct FeedbackCenterAnnouncementState {
    private var announcedID: String?

    mutating func consume(
        visible: FeedbackCenterItemConfiguration?
    ) -> String? {
        guard let visible else {
            announcedID = nil
            return nil
        }
        guard announcedID != visible.feedbackID else { return nil }

        announcedID = visible.feedbackID
        return visible.message
    }
}

enum FeedbackCenterLayoutCandidate: Equatable {
    case horizontal
    case vertical
}

struct FeedbackCenterSymbolRenderingPolicy: Equatable {
    let systemName: String
    let accessibilityHidden: Bool
}

struct FeedbackCenterActionRenderingPolicy: Equatable {
    let visibleLabel: String
    let accessibilityLabel: String
    let minimumTarget: CGSize
    let symbol: FeedbackCenterSymbolRenderingPolicy?
}

struct FeedbackCenterRenderingPolicy: Equatable {
    static let minimumActionTarget = CGSize(width: 44, height: 44)

    let toneSymbol: FeedbackCenterSymbolRenderingPolicy
    let action: FeedbackCenterActionRenderingPolicy?
    let dismiss: FeedbackCenterActionRenderingPolicy?
    let layoutCandidates: [FeedbackCenterLayoutCandidate]

    init(configuration: FeedbackCenterItemConfiguration) {
        let toneSymbolName = switch configuration.tone {
        case .default: "info.circle.fill"
        case .success: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .danger: "exclamationmark.octagon.fill"
        }
        toneSymbol = FeedbackCenterSymbolRenderingPolicy(
            systemName: toneSymbolName,
            accessibilityHidden: true
        )

        if let label = configuration.actionLabel,
           configuration.actionCallback != nil {
            action = FeedbackCenterActionRenderingPolicy(
                visibleLabel: label,
                accessibilityLabel: label,
                minimumTarget: Self.minimumActionTarget,
                symbol: nil
            )
        } else {
            action = nil
        }

        if configuration.hold || configuration.actionCallback != nil,
           configuration.manualCallback != nil {
            dismiss = FeedbackCenterActionRenderingPolicy(
                visibleLabel: configuration.dismissLabel,
                accessibilityLabel: configuration.dismissA11yLabel,
                minimumTarget: Self.minimumActionTarget,
                symbol: FeedbackCenterSymbolRenderingPolicy(
                    systemName: "xmark",
                    accessibilityHidden: true
                )
            )
        } else {
            dismiss = nil
        }

        layoutCandidates = [.horizontal, .vertical]
    }
}

struct FeedbackCenterButtonLabel: View {
    let renderingPolicy: FeedbackCenterActionRenderingPolicy

    var body: some View {
        HStack(spacing: renderingPolicy.symbol == nil ? 0 : 5) {
            if let symbol = renderingPolicy.symbol {
                Image(systemName: symbol.systemName)
                    .accessibilityHidden(symbol.accessibilityHidden)
            }
            Text(renderingPolicy.visibleLabel)
        }
        .frame(
            minWidth: renderingPolicy.minimumTarget.width,
            minHeight: renderingPolicy.minimumTarget.height
        )
        .contentShape(Rectangle())
    }
}

struct FirstlightFeedbackCenterControl: View {
    @Environment(\.colorScheme) private var colorScheme
    let configuration: FeedbackCenterItemConfiguration
    let tokens: NativeUITokens
    let onAction: () -> Void
    let onDismiss: () -> Void
    let onAccessibilityFocusChanged: (Bool) -> Void
    let renderingPolicy: FeedbackCenterRenderingPolicy

    @AccessibilityFocusState private var focusedControl: FeedbackCenterFocusedControl?

    init(
        configuration: FeedbackCenterItemConfiguration,
        tokens: NativeUITokens,
        onAction: @escaping () -> Void,
        onDismiss: @escaping () -> Void,
        onAccessibilityFocusChanged: @escaping (Bool) -> Void
    ) {
        self.configuration = configuration
        self.tokens = tokens
        self.onAction = onAction
        self.onDismiss = onDismiss
        self.onAccessibilityFocusChanged = onAccessibilityFocusChanged
        renderingPolicy = FeedbackCenterRenderingPolicy(configuration: configuration)
    }

    @ViewBuilder
    var body: some View {
        if renderingPolicy.layoutCandidates.contains(.vertical) {
            ViewThatFits(in: .horizontal) {
                horizontalLayout
                verticalLayout
            }
            .feedbackCenterNoticeChrome(tokens: tokens, warning: warningPair)
            .onChange(of: focusedControl) { _, focusedControl in
                onAccessibilityFocusChanged(focusedControl != nil)
            }
        } else {
            horizontalLayout
                .feedbackCenterNoticeChrome(tokens: tokens, warning: warningPair)
                .onChange(of: focusedControl) { _, focusedControl in
                    onAccessibilityFocusChanged(focusedControl != nil)
                }
        }
    }

    private var horizontalLayout: some View {
        HStack(alignment: .center, spacing: 12) {
            toneSymbol
            message
            Spacer(minLength: 8)
            actions
        }
    }

    private var verticalLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                toneSymbol
                message
            }

            if renderingPolicy.action != nil || renderingPolicy.dismiss != nil {
                actions
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private var message: some View {
        Text(configuration.message)
            .font(.body)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isStaticText)
    }

    private var toneSymbol: some View {
        Image(systemName: renderingPolicy.toneSymbol.systemName)
            .font(.title3.weight(.semibold))
            .foregroundStyle(accentColor)
            .accessibilityHidden(renderingPolicy.toneSymbol.accessibilityHidden)
    }

    @ViewBuilder
    private var actions: some View {
        HStack(spacing: 4) {
            if let action = renderingPolicy.action {
                Button {
                    onAction()
                } label: {
                    FeedbackCenterButtonLabel(renderingPolicy: action)
                }
                .firstlightGlassButtonStyle(prominent: false)
                .controlSize(.regular)
                .tint(accentColor)
                .accessibilityLabel(Text(action.accessibilityLabel))
                .accessibilityFocused($focusedControl, equals: .action)
            }

            if let dismiss = renderingPolicy.dismiss {
                Button {
                    onDismiss()
                } label: {
                    FeedbackCenterButtonLabel(renderingPolicy: dismiss)
                }
                .firstlightGlassButtonStyle(prominent: false)
                .controlSize(.regular)
                .tint(warningPair?.foreground)
                .accessibilityLabel(Text(dismiss.accessibilityLabel))
                .accessibilityFocused($focusedControl, equals: .dismiss)
            }
        }
    }

    private var accentColor: Color {
        switch configuration.tone {
        case .default: tokens.primary
        case .success: Color(uiColor: .systemGreen)
        case .warning: warningPair?.foreground ?? tokens.onSurface
        case .danger: tokens.destructive
        }
    }

    private var warningPair: (background: Color, foreground: Color)? {
        guard configuration.tone == .warning else { return nil }
        let pair = FirstlightStatusLabelTokens.from(
            theme: tokens, tone: .warning,
            traits: UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light),
            warningColors: configuration.warningColors
        )
        return (Color(uiColor: pair.background), Color(uiColor: pair.foreground))
    }
}

private extension View {
    func feedbackCenterNoticeChrome(tokens: NativeUITokens, warning: (background: Color, foreground: Color)?) -> some View {
        padding(.leading, 16)
            .padding(.trailing, 10)
            .padding(.vertical, 10)
            .foregroundStyle(warning?.foreground ?? tokens.onSurface)
            .modifier(FeedbackCenterNoticeSurface(warningBackground: warning?.background))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The notice floats over the screen, in the controls layer, so iOS 26 and
/// later draw it on Liquid Glass, tinted with the warning colour for a warning.
/// Earlier iOS keeps the material card with its hairline and shadow.
private struct FeedbackCenterNoticeSurface: ViewModifier {
    let warningBackground: Color?

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
    }

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if firstlightUsesLiquidGlass, #available(iOS 26.0, *) {
            content.glassEffect(warningBackground.map { Glass.regular.tint($0) } ?? .regular, in: shape)
        } else {
            fallback(content)
        }
        #else
        fallback(content)
        #endif
    }

    private func fallback(_ content: Content) -> some View {
        content
            .background(
                warningBackground.map { AnyShapeStyle($0) } ?? AnyShapeStyle(Material.regular),
                in: shape
            )
            .overlay {
                shape
                    .stroke(Color(uiColor: .separator).opacity(0.35), lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(0.12), radius: 14, y: 5)
    }
}
