import Foundation

enum FeedbackCenterTone: String, CaseIterable {
    case `default`
    case success
    case warning
    case danger
}

enum FeedbackCenterWireEvent: Equatable {
    case press(callbackID: Int, nodeID: Int)
}

enum FeedbackCenterTiming {
    static let minimumDuration: TimeInterval = 4
    static let maximumMessageDuration: TimeInterval = 10
    static let actionExtension: TimeInterval = 2
    static let assistiveTechnologyMultiplier: Double = 2

    static func automaticDuration(
        message: String,
        hasAction: Bool,
        assistiveTechnologyActive: Bool
    ) -> TimeInterval {
        let additionalReadingTime = max(0, Double(message.count - 40) / 40)
        var duration = min(
            maximumMessageDuration,
            minimumDuration + additionalReadingTime
        )

        if hasAction {
            duration += actionExtension
        }
        if assistiveTechnologyActive {
            duration *= assistiveTechnologyMultiplier
        }

        return duration
    }
}

struct FeedbackCenterItemConfiguration: Equatable, Identifiable {
    let nodeID: Int
    let feedbackID: String
    let message: String
    let tone: FeedbackCenterTone
    let hold: Bool
    let actionLabel: String?
    let actionCallback: Int?
    let timeoutCallback: Int?
    let manualCallback: Int?
    let dismissLabel: String
    let dismissA11yLabel: String
    var warningColors = FirstlightWarningColors()

    private let hasValidIdentity: Bool
    private let hasValidMessage: Bool
    private let hasValidTone: Bool

    var id: String { feedbackID }
    var isProblem: Bool { tone == .warning || tone == .danger }

    var isEligible: Bool {
        hasValidIdentity
            && hasValidMessage
            && hasValidTone
            && (hold ? manualCallback != nil : timeoutCallback != nil)
    }

    init(node: NativeUINode) {
        nodeID = node.id
        warningColors = FirstlightWarningColors(node: node)

        let decodedID = node.props.getString("feedback_id")
        feedbackID = decodedID
        hasValidIdentity = !decodedID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        let decodedMessage = node.props.getString("message")
        message = decodedMessage
        hasValidMessage = !decodedMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        let decodedTone = FeedbackCenterTone(
            rawValue: node.props.getString("tone", default: "default")
        )
        tone = decodedTone ?? .default
        hasValidTone = decodedTone != nil

        hold = node.props.getBool("hold")

        let decodedActionLabel = node.props.getString("action_label")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let decodedActionCallback = Self.callback(node.props.getCallbackId("on_action"))
        if !decodedActionLabel.isEmpty, let decodedActionCallback {
            actionLabel = decodedActionLabel
            actionCallback = decodedActionCallback
        } else {
            actionLabel = nil
            actionCallback = nil
        }

        timeoutCallback = Self.callback(node.props.getCallbackId("on_timeout"))
        manualCallback = Self.callback(node.props.getCallbackId("on_manual"))
        dismissLabel = node.props.getString("dismiss_label", default: "Dismiss")
        dismissA11yLabel = node.props.getString("dismiss_a11y_label", default: "Dismiss feedback")
    }

    init(
        nodeID: Int,
        feedbackID: String,
        message: String,
        tone: FeedbackCenterTone = .default,
        hold: Bool = false,
        actionLabel: String? = nil,
        actionCallback: Int? = nil,
        timeoutCallback: Int? = 1,
        manualCallback: Int? = nil,
        dismissLabel: String = "Dismiss",
        dismissA11yLabel: String = "Dismiss feedback"
    ) {
        self.nodeID = nodeID
        self.feedbackID = feedbackID
        self.message = message
        self.tone = tone
        self.hold = hold

        let trimmedAction = actionLabel?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmedAction, !trimmedAction.isEmpty, let actionCallback, actionCallback != 0 {
            self.actionLabel = trimmedAction
            self.actionCallback = actionCallback
        } else {
            self.actionLabel = nil
            self.actionCallback = nil
        }

        self.timeoutCallback = Self.callback(timeoutCallback ?? 0)
        self.manualCallback = Self.callback(manualCallback ?? 0)
        self.dismissLabel = dismissLabel.isEmpty ? "Dismiss" : dismissLabel
        self.dismissA11yLabel = dismissA11yLabel.isEmpty ? "Dismiss feedback" : dismissA11yLabel
        hasValidIdentity = !feedbackID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        hasValidMessage = !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        hasValidTone = true
    }

    func automaticDuration(assistiveTechnologyActive: Bool) -> TimeInterval {
        FeedbackCenterTiming.automaticDuration(
            message: message,
            hasAction: actionCallback != nil,
            assistiveTechnologyActive: assistiveTechnologyActive
        )
    }

    private static func callback(_ value: Int) -> Int? {
        value == 0 ? nil : value
    }
}

struct FeedbackCenterQueueState {
    private(set) var items: [FeedbackCenterItemConfiguration] = []
    private(set) var elapsed: TimeInterval = 0
    private(set) var isPaused = false

    private var tombstones: Set<String> = []
    private var clock: TimeInterval
    private var assistiveTechnologyActive: Bool
    private var corner = false

    init(now: TimeInterval, assistiveTechnologyActive: Bool = false) {
        clock = now
        self.assistiveTechnologyActive = assistiveTechnologyActive
    }

    var visible: FeedbackCenterItemConfiguration? { items.first }
    var pendingIDs: [String] { items.dropFirst().map(\.feedbackID) }

    var visibleDuration: TimeInterval {
        guard let visible, !visible.hold else { return .infinity }
        if corner {
            guard !visible.isProblem else { return .infinity }
            let seconds: TimeInterval = visible.actionCallback == nil ? 4 : 10
            return seconds * (assistiveTechnologyActive ? FeedbackCenterTiming.assistiveTechnologyMultiplier : 1)
        }
        return visible.automaticDuration(
            assistiveTechnologyActive: assistiveTechnologyActive
        )
    }

    var remaining: TimeInterval {
        max(0, visibleDuration - elapsed)
    }

    @discardableResult
    mutating func setAssistiveTechnologyActive(
        _ active: Bool,
        at now: TimeInterval
    ) -> FeedbackCenterWireEvent? {
        let expectedID = visible?.feedbackID
        synchronize(to: now)
        assistiveTechnologyActive = active
        return timeoutIfDue(feedbackID: expectedID, now: now)
    }

    @discardableResult
    mutating func reconcile(
        _ published: [FeedbackCenterItemConfiguration],
        now: TimeInterval,
        corner: Bool = false
    ) -> FeedbackCenterWireEvent? {
        synchronize(to: now)
        self.corner = corner

        let publishedIDs = Set(
            published.lazy
                .map(\.feedbackID)
                .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        )
        tombstones.formIntersection(publishedIDs)

        let idCounts = Dictionary(grouping: published, by: \.feedbackID).mapValues(\.count)
        let eligible = published.filter {
            $0.isEligible && idCounts[$0.feedbackID] == 1 && !tombstones.contains($0.feedbackID)
                && (!corner || $0.manualCallback != nil)
        }

        let previousVisibleID = visible?.feedbackID
        if corner {
            items = eligible.filter(\.hold) + eligible.reversed().filter { !$0.hold }
        } else {
            let eligibleByID = Dictionary(uniqueKeysWithValues: eligible.map { ($0.feedbackID, $0) })
            let retainedIDs = Set(items.map(\.feedbackID))
            items = items.compactMap { eligibleByID[$0.feedbackID] }
                + eligible.filter { !retainedIDs.contains($0.feedbackID) }
        }

        if visible?.feedbackID != previousVisibleID {
            elapsed = 0
            clock = now
        } else if visible == nil {
            elapsed = 0
            clock = now
        }

        return timeoutIfDue(feedbackID: previousVisibleID, now: now)
    }

    mutating func action(
        feedbackID: String,
        now: TimeInterval
    ) -> FeedbackCenterWireEvent? {
        guard visible?.feedbackID == feedbackID else { return nil }
        synchronize(to: now)
        guard let visible, let callbackID = visible.actionCallback else { return nil }
        return complete(
            feedbackID: visible.feedbackID,
            event: .press(callbackID: callbackID, nodeID: visible.nodeID),
            now: now
        )
    }

    mutating func timeout(
        feedbackID: String,
        now: TimeInterval
    ) -> FeedbackCenterWireEvent? {
        guard !isPaused, visible?.feedbackID == feedbackID else { return nil }
        synchronize(to: now)
        guard let visible, visibleDuration.isFinite, let callbackID = visible.timeoutCallback else {
            return nil
        }
        return complete(
            feedbackID: visible.feedbackID,
            event: .press(callbackID: callbackID, nodeID: visible.nodeID),
            now: now
        )
    }

    mutating func manualDismiss(
        feedbackID: String,
        now: TimeInterval
    ) -> FeedbackCenterWireEvent? {
        guard visible?.feedbackID == feedbackID else { return nil }
        synchronize(to: now)
        guard let visible, let callbackID = visible.manualCallback else { return nil }
        return complete(
            feedbackID: visible.feedbackID,
            event: .press(callbackID: callbackID, nodeID: visible.nodeID),
            now: now
        )
    }

    @discardableResult
    mutating func advance(
        by interval: TimeInterval,
        feedbackID: String
    ) -> FeedbackCenterWireEvent? {
        guard interval > 0,
              !isPaused,
              let visible,
              visible.feedbackID == feedbackID,
              !visible.hold else { return nil }

        let advancedTime = clock + interval
        synchronize(to: advancedTime)
        return timeoutIfDue(feedbackID: feedbackID, now: advancedTime)
    }

    @discardableResult
    mutating func pause(at now: TimeInterval) -> FeedbackCenterWireEvent? {
        guard !isPaused else { return nil }
        let expectedID = visible?.feedbackID
        synchronize(to: now)
        let event = timeoutIfDue(feedbackID: expectedID, now: now)
        isPaused = true
        return event
    }

    @discardableResult
    mutating func resume(at now: TimeInterval) -> FeedbackCenterWireEvent? {
        guard isPaused else { return nil }
        clock = now
        isPaused = false
        return timeoutIfDue(feedbackID: visible?.feedbackID, now: now)
    }

    private mutating func synchronize(to now: TimeInterval) {
        defer { clock = max(clock, now) }
        guard now > clock, !isPaused, let visible, !visible.hold else { return }
        elapsed = min(visibleDuration, elapsed + (now - clock))
    }

    private mutating func complete(
        feedbackID: String,
        event: FeedbackCenterWireEvent,
        now: TimeInterval
    ) -> FeedbackCenterWireEvent? {
        guard visible?.feedbackID == feedbackID else { return nil }

        tombstones.insert(feedbackID)
        items.removeFirst()
        elapsed = 0
        clock = max(clock, now)
        return event
    }

    private mutating func timeoutIfDue(
        feedbackID: String?,
        now: TimeInterval
    ) -> FeedbackCenterWireEvent? {
        guard !isPaused,
              let feedbackID,
              visible?.feedbackID == feedbackID,
              visible?.hold == false,
              remaining == 0 else { return nil }

        return timeout(feedbackID: feedbackID, now: now)
    }
}
