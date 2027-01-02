import Accessibility
import SwiftUI

// The host can start at the window edge or inside its safe area. Measure
// both the status area and the selected stack's bar relative to the host.
struct FeedbackNavigationInset: UIViewRepresentable {
    @Binding var inset: CGFloat

    func makeUIView(context: Context) -> Probe { Probe() }

    func updateUIView(_ view: Probe, context: Context) {
        view.report = { if inset != $0 { inset = $0 } }
        view.setNeedsLayout()
    }

    final class Probe: UIView {
        var report: ((CGFloat) -> Void)?
        private var observations: [NSKeyValueObservation] = []
        private weak var bar: UINavigationBar?
        private weak var tabs: UITabBarController?
        private var selection: NSKeyValueObservation?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            // A full-screen viewer detaches the tab host. Let UIKit finish
            // restoring the selected stack before measuring it again.
            DispatchQueue.main.async { [weak self] in self?.setNeedsLayout() }
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            setNeedsLayout()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard let window else { return }
            let invalidate: @Sendable () -> Void = { [weak self] in
                MainActor.assumeIsolated { self?.setNeedsLayout() }
            }
            func visibleBar(_ controller: UIViewController?) -> UINavigationBar? {
                guard let controller, let view = controller.viewIfLoaded,
                      view.window === window, !view.isHidden else { return nil }
                if let tabs = controller as? UITabBarController {
                    if self.tabs !== tabs {
                        self.tabs = tabs
                        selection = tabs.observe(\.selectedIndex) { _, _ in invalidate() }
                    }
                    return visibleBar(tabs.selectedViewController)
                }
                if let navigation = controller as? UINavigationController {
                    return navigation.navigationBar
                }
                for child in controller.children.reversed() {
                    if let bar = visibleBar(child) { return bar }
                }
                return nil
            }
            let current = visibleBar(window.rootViewController)
            if current !== bar {
                bar = current
                observations = []
                if let current {
                    // UIKit changes bar geometry on the main thread, including
                    // large-title collapse without a new PHP publication.
                    observations = [
                        current.observe(\.bounds) { _, _ in invalidate() },
                        current.observe(\.center) { _, _ in invalidate() },
                        current.observe(\.isHidden) { _, _ in invalidate() },
                    ]
                }
            }
            let bottom = current.flatMap { $0.isHidden ? nil : $0.convert($0.bounds, to: self).maxY } ?? 0
            let safeTop = window.convert(window.bounds.inset(by: window.safeAreaInsets), to: self).minY
            DispatchQueue.main.async { [weak self] in self?.report?(max(0, safeTop, bottom)) }
        }
    }
}

private struct FeedbackCenterSchedule: Equatable {
    let feedbackID: String?
    let suspended: Bool
    let held: Bool
    let duration: TimeInterval
}

struct FirstlightFeedbackCenterHost<Content: View>: View {
    let centerNode: NativeUINode?
    let content: Content

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControlEnabled
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var themeStore = NativeUITheme.shared

    @State private var queue = FeedbackCenterQueueState(now: 0)
    @State private var announcements = FeedbackCenterAnnouncementState()
    @State private var accessibilityControlFocused = false
    @State private var navigationInset: CGFloat = -1
    @State private var expandedID: String?

    private var corner: Bool { centerNode?.props.getString("position") == "corner" }

    init(centerNode: NativeUINode?, @ViewBuilder content: () -> Content) {
        self.centerNode = centerNode
        self.content = content()
    }

    private var configurations: [FeedbackCenterItemConfiguration] {
        centerNode?.children
            .filter { $0.type == "firstlight.feedback-item" }
            .map(FeedbackCenterItemConfiguration.init(node:)) ?? []
    }

    private var isSuspended: Bool {
        scenePhase != .active || accessibilityControlFocused || expandedID != nil
    }

    private var schedule: FeedbackCenterSchedule {
        FeedbackCenterSchedule(
            feedbackID: queue.visible?.feedbackID,
            suspended: isSuspended,
            held: queue.visible?.hold ?? true,
            duration: queue.visibleDuration
        )
    }

    var body: some View {
        let top = corner || centerNode?.props.getString("position") == "top"
        ZStack(alignment: top ? .top : .bottom) {
            content
                .accessibilityHidden(expandedID != nil)

            if top {
                FeedbackNavigationInset(inset: $navigationInset)
                    // The tab's stack may have mounted since the last notice.
                    .id(queue.visible?.feedbackID)
                    .frame(height: 0)
                    .allowsHitTesting(false)
                    .transition(.identity)
            }
            if let visible = queue.visible, !corner || visible.hold {
                FirstlightFeedbackCenterControl(
                    configuration: visible,
                    tokens: themeStore.resolve(for: colorScheme),
                    onAction: {
                        performAction(feedbackID: visible.feedbackID)
                    },
                    onDismiss: {
                        performManualDismiss(feedbackID: visible.feedbackID)
                    },
                    onAccessibilityFocusChanged: { focused in
                        accessibilityControlFocused = focused
                    }
                )
                .id(visible.feedbackID)
                // Keeps a readable width on iPad, and clear of the side insets in landscape.
                .frame(maxWidth: 560)
                .safeAreaPadding(.horizontal, 12)
                .safeAreaPadding(top ? .top : .bottom, 12)
                .padding(.top, top ? max(0, navigationInset) : 0)
                .opacity(corner && navigationInset < 0 ? 0 : 1)
                .transition(FeedbackCenterPresentation.transition(
                    reduceMotion: reduceMotion || corner, edge: top ? .top : .bottom
                ))
                .zIndex(1)
            }
        }
        .overlay {
            if let expandedID {
                Color.clear.contentShape(Rectangle()).ignoresSafeArea()
                    .onTapGesture { performManualDismiss(feedbackID: expandedID) }
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .topTrailing) {
            if corner, let centerNode, let visible = queue.visible, !visible.hold, navigationInset >= 0 {
                FeedbackCorner(
                    center: centerNode, item: visible, pending: queue.items.count - 1,
                    expanded: expandedID == visible.id,
                    open: { expandedID = visible.id },
                    action: { performAction(feedbackID: visible.id) },
                    dismiss: { performManualDismiss(feedbackID: visible.id) },
                    focused: { accessibilityControlFocused = $0 }
                )
                .id(visible.id)
                .padding(.top, navigationInset)
                .safeAreaPadding(.horizontal, 8)
                .transition(.opacity)
            }
        }
        .animation(
            reduceMotion || corner ? .easeOut(duration: 0.2) : .spring(duration: 0.32),
            value: queue.visible?.feedbackID
        )
        .onAppear {
            updateAssistiveTechnology()
            reconcile(configurations)
            updateSuspension()
            announceVisibleItem()
        }
        .onChange(of: configurations) { _, configurations in
            reconcile(configurations)
        }
        .onChange(of: corner) { _, _ in reconcile(configurations) }
        .onChange(of: expandedID) { _, _ in updateSuspension() }
        .onChange(of: scenePhase) { _, _ in
            updateSuspension()
        }
        .onChange(of: accessibilityControlFocused) { _, _ in
            updateSuspension()
        }
        .onChange(of: voiceOverEnabled) { _, _ in
            updateAssistiveTechnology()
        }
        .onChange(of: switchControlEnabled) { _, _ in
            updateAssistiveTechnology()
        }
        .onChange(of: queue.visible?.feedbackID) { _, _ in
            announceVisibleItem()
        }
        .task(id: schedule) {
            await scheduleAutomaticTimeout(schedule)
        }
    }

    private func reconcile(_ configurations: [FeedbackCenterItemConfiguration]) {
        let previousVisibleID = queue.visible?.feedbackID
        let event = queue.reconcile(configurations, now: Self.now, corner: corner)
        if !corner || queue.visible?.hold == true || queue.visible?.id != expandedID {
            expandedID = nil
        }
        if queue.visible?.feedbackID != previousVisibleID {
            accessibilityControlFocused = false
        }
        send(event)
        updateSuspension()
    }

    private func updateSuspension() {
        if isSuspended {
            send(queue.pause(at: Self.now))
        } else {
            send(queue.resume(at: Self.now))
        }
    }

    private func updateAssistiveTechnology() {
        send(queue.setAssistiveTechnologyActive(
            voiceOverEnabled || switchControlEnabled,
            at: Self.now
        ))
    }

    private func performAction(feedbackID: String) {
        guard feedbackID == queue.visible?.id else { return }
        expandedID = nil
        accessibilityControlFocused = false
        send(queue.action(feedbackID: feedbackID, now: Self.now))
    }

    private func performManualDismiss(feedbackID: String) {
        guard feedbackID == queue.visible?.id else { return }
        expandedID = nil
        accessibilityControlFocused = false
        send(queue.manualDismiss(feedbackID: feedbackID, now: Self.now))
    }

    private func scheduleAutomaticTimeout(
        _ scheduled: FeedbackCenterSchedule
    ) async {
        guard let scheduledID = scheduled.feedbackID,
              !scheduled.suspended,
              !scheduled.held,
              queue.visible?.feedbackID == scheduledID,
              queue.remaining.isFinite else { return }

        guard queue.remaining > 0 else {
            send(queue.timeout(feedbackID: scheduledID, now: Self.now))
            return
        }

        let delay = queue.remaining
        do {
            try await Task.sleep(for: .seconds(delay))
        } catch {
            return
        }
        guard !Task.isCancelled else { return }

        send(queue.timeout(feedbackID: scheduledID, now: Self.now))
    }

    private func send(_ event: FeedbackCenterWireEvent?) {
        guard case let .press(callbackID, nodeID)? = event else { return }
        NativeUIBridge.sendPressEvent(callbackID, nodeId: nodeID)
    }

    private func announceVisibleItem() {
        if let message = announcements.consume(visible: queue.visible) {
            AccessibilityNotification.Announcement(message).post()
        }
    }

    nonisolated private static var now: TimeInterval {
        Date.timeIntervalSinceReferenceDate
    }
}
