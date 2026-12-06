import SwiftUI

struct ChatAttachment: Equatable, Identifiable {
    let id: String
    let kind: String
    let path: String
    let url: String
    let name: String
    let mime: String
    let size: Int
    let width: Int
    let height: Int
    /// 0 to 1 while sending, or below 0 when there's nothing to show.
    let progress: Double
    let accessibilityLabel: String
    let onOpen: Int

    var isImage: Bool { kind == "image" }

    /// What an image loads from: a local file, or its https URL.
    var imageURL: URL? {
        if !path.isEmpty { return URL(fileURLWithPath: path) }
        return URL(string: url)
    }

    var aspectRatio: CGFloat? {
        width > 0 && height > 0 ? CGFloat(width) / CGFloat(height) : nil
    }
}

struct ChatMessage: Equatable, Identifiable {
    let id: String
    let author: String
    let authorName: String
    let body: String
    let sentAt: Int64
    let status: String
    let statusLine: String
    /// "sent", "delivered" or "read" when the chat draws ticks, else empty.
    let tick: String
    let tickLabel: String
    let readBy: [String]
    let actions: [String]
    let photosText: String
    let attachments: [ChatAttachment]

    var failed: Bool { status == "failed" }
    var date: Date { Date(timeIntervalSince1970: TimeInterval(sentAt) / 1000) }
}

struct ChatAction: Equatable, Identifiable {
    let key: String
    let label: String
    let destructive: Bool
    let icon: String
    let onSelect: Int

    var id: String { key }
}

struct ChatRendererConfiguration: Equatable {
    var nodeID: Int
    var label: String
    var me: String
    var messages: [ChatMessage]
    var actions: [ChatAction]
    var typingText: String
    var hasOlder: Bool
    var scrollTo: String
    var windowed: Bool
    var count: Int
    var windowFrom: Int
    var windowTo: Int
    var locale: Locale
    var timeZone: TimeZone
    var copyLabel: String
    var retryLabel: String
    var notSentLabel: String
    var youLabel: String
    var newMessagesLabel: String
    var fileLabel: String
    var openAttachmentLabel: String
    var closeLabel: String
    var onLoadOlder: Int
    var onRead: Int
    var onRetry: Int
    var onWindowChange: Int

    init(node: NativeUINode) {
        let props = node.props
        nodeID = node.id
        label = props.getString("label")
        me = props.getString("me")
        messages = Self.parseMessages(props.getString("messages_json", default: "[]"))
        actions = Self.parseActions(props.getString("actions_json", default: "[]"))
        typingText = props.getString("typing_text")
        hasOlder = props.getBool("has_older")
        scrollTo = props.getString("scroll_to")
        windowed = props.getBool("windowed")
        count = props.getInt("count")
        windowFrom = props.getInt("window_from")
        windowTo = props.getInt("window_to", default: -1)
        let localeID = props.getString("locale")
        locale = localeID.isEmpty ? .current : Locale(identifier: localeID)
        timeZone = TimeZone(identifier: props.getString("timezone")) ?? .current
        copyLabel = props.getString("copy_label", default: "Copy")
        retryLabel = props.getString("retry_label", default: "Try again")
        notSentLabel = props.getString("not_sent_label", default: "Not sent")
        youLabel = props.getString("you_label", default: "You")
        newMessagesLabel = props.getString("new_messages_label", default: "New messages")
        fileLabel = props.getString("file_label", default: "File, :name, :size")
        openAttachmentLabel = props.getString("open_attachment_label", default: "Open :name")
        closeLabel = props.getString("close_label", default: "Close")
        onLoadOlder = props.getCallbackId("on_load_older")
        onRead = props.getCallbackId("on_read")
        onRetry = props.getCallbackId("on_retry")
        onWindowChange = props.getCallbackId("on_window_change")
    }

    func isOutgoing(_ message: ChatMessage) -> Bool { message.author == me }

    func action(_ key: String) -> ChatAction? { actions.first { $0.key == key } }

    static func parseMessages(_ json: String) -> [ChatMessage] {
        jsonObjects(json).map { item in
            ChatMessage(
                id: item.string("id"),
                author: item.string("author"),
                authorName: item.string("author_name"),
                body: item.string("body"),
                sentAt: (item["sent_at"] as? NSNumber)?.int64Value ?? 0,
                status: item.string("status"),
                statusLine: item.string("status_line"),
                tick: item.string("tick"),
                tickLabel: item.string("tick_label"),
                readBy: item["read_by"] as? [String] ?? [],
                actions: item["actions"] as? [String] ?? [],
                photosText: item.string("photos_text"),
                attachments: (item["attachments"] as? [[String: Any]] ?? []).map { attachment in
                    ChatAttachment(
                        id: attachment.string("id"),
                        kind: attachment.string("kind"),
                        path: attachment.string("path"),
                        url: attachment.string("url"),
                        name: attachment.string("name"),
                        mime: attachment.string("mime"),
                        size: (attachment["size"] as? NSNumber)?.intValue ?? 0,
                        width: (attachment["width"] as? NSNumber)?.intValue ?? 0,
                        height: (attachment["height"] as? NSNumber)?.intValue ?? 0,
                        progress: (attachment["progress"] as? NSNumber)?.doubleValue ?? -1,
                        accessibilityLabel: attachment.string("a11y_label"),
                        onOpen: (attachment["on_open"] as? NSNumber)?.intValue ?? 0
                    )
                }
            )
        }
    }

    static func parseActions(_ json: String) -> [ChatAction] {
        jsonObjects(json).map { item in
            ChatAction(
                key: item.string("key"),
                label: item.string("label"),
                destructive: (item["destructive"] as? Bool) ?? false,
                icon: item.string("icon"),
                onSelect: (item["on_select"] as? NSNumber)?.intValue ?? 0
            )
        }
    }

    static func jsonObjects(_ json: String) -> [[String: Any]] {
        guard let data = json.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return array
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.nodeID == rhs.nodeID && lhs.messages == rhs.messages && lhs.actions == rhs.actions
            && lhs.typingText == rhs.typingText && lhs.hasOlder == rhs.hasOlder && lhs.scrollTo == rhs.scrollTo
            && lhs.windowed == rhs.windowed && lhs.count == rhs.count && lhs.windowFrom == rhs.windowFrom
            && lhs.windowTo == rhs.windowTo && lhs.me == rhs.me && lhs.label == rhs.label
    }
}

private extension Dictionary where Key == String, Value == Any {
    func string(_ key: String) -> String {
        if let value = self[key] as? String { return value }
        if let value = self[key] as? NSNumber { return value.stringValue }
        return ""
    }
}

/// One drawn entry of the transcript, oldest first.
enum ChatRow: Equatable, Identifiable {
    /// `index` is the message's absolute index; `startsGroup` / `endsGroup` mark the oldest
    /// and newest message of a run from one author.
    case message(ChatMessage, index: Int, outgoing: Bool, startsGroup: Bool, endsGroup: Bool, showsAuthorName: Bool)
    case day(DateComponents)
    /// A message outside the published window, drawn at its last known height.
    case placeholder(Int)
    case older
    case typing

    var id: String {
        switch self {
        case let .message(message, _, _, _, _, _): "m:\(message.id)"
        case let .day(day): String(format: "d:%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
        case let .placeholder(index): "p:\(index)"
        case .older: "older"
        case .typing: "typing"
        }
    }
}

enum ChatLayout {
    /// Consecutive messages from one author within this gap form a group.
    static let groupGapMillis: Int64 = 5 * 60 * 1000

    /// How close the visible rows may come to an unpublished edge before a new window is asked for.
    static let windowMargin = 10

    static func rows(_ configuration: ChatRendererConfiguration) -> [ChatRow] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = configuration.timeZone
        let messages = configuration.messages
        let otherAuthors = Set(messages.map(\.author).filter { $0 != configuration.me })
        let first = configuration.windowed ? configuration.windowFrom : 0
        var rows: [ChatRow] = []

        if configuration.hasOlder && first == 0 { rows.append(.older) }
        if configuration.windowed { rows += (0..<max(0, first)).map(ChatRow.placeholder) }

        func day(_ message: ChatMessage) -> DateComponents {
            calendar.dateComponents([.year, .month, .day], from: message.date)
        }

        func sameGroup(_ earlier: ChatMessage?, _ later: ChatMessage?) -> Bool {
            guard let earlier, let later, earlier.author == later.author else { return false }
            return later.sentAt - earlier.sentAt <= groupGapMillis && day(earlier) == day(later)
        }

        var previousDay: DateComponents?
        for (position, message) in messages.enumerated() {
            let messageDay = day(message)
            if messageDay != previousDay { rows.append(.day(messageDay)) }
            let previous = position > 0 ? messages[position - 1] : nil
            let next = position + 1 < messages.count ? messages[position + 1] : nil
            let startsGroup = previousDay != messageDay || !sameGroup(previous, message)
            let outgoing = message.author == configuration.me
            rows.append(.message(
                message,
                index: first + position,
                outgoing: outgoing,
                startsGroup: startsGroup,
                endsGroup: !sameGroup(message, next),
                showsAuthorName: startsGroup && !outgoing && otherAuthors.count > 1 && !message.authorName.isEmpty
            ))
            previousDay = messageDay
        }

        if configuration.windowed {
            let last = first + messages.count
            if last < configuration.count { rows += (last..<configuration.count).map(ChatRow.placeholder) }
        }
        if !configuration.typingText.isEmpty { rows.append(.typing) }
        return rows
    }

    /// The window to ask for when the visible messages run from `low` to `high` (absolute
    /// indices), or nil when the published window still covers them with room to spare.
    static func window(for configuration: ChatRendererConfiguration, low: Int, high: Int) -> (from: Int, to: Int)? {
        guard configuration.windowed, configuration.count > 0 else { return nil }
        let from = configuration.windowFrom
        let to = configuration.windowTo
        let nearStart = from > 0 && low < from + windowMargin
        let nearEnd = to < configuration.count - 1 && high > to - windowMargin
        guard nearStart || nearEnd else { return nil }

        let size = min(max(to - from + 1, high - low + 1 + 2 * windowMargin), configuration.count)
        let start = min(max((low + high) / 2 - size / 2, 0), configuration.count - size)
        return (start, start + size - 1)
    }
}

enum ChatRendererEvent: Equatable {
    case press(callbackId: Int, nodeId: Int)
    /// Carries an ID, or "from,to" for a window change, as the event text.
    case text(callbackId: Int, nodeId: Int, text: String)
}

struct ChatRendererEvents {
    let send: @MainActor (ChatRendererEvent) -> Void

    static let native = ChatRendererEvents { event in
        switch event {
        case let .press(callbackId, nodeId):
            NativeUIBridge.sendPressEvent(callbackId, nodeId: nodeId)
        case let .text(callbackId, nodeId, text):
            NativeUIBridge.sendTextChangeEvent(callbackId, nodeId: nodeId, text: text)
        }
    }
}

/// What a publication changed at the newest end of the transcript.
struct ChatArrivals: Equatable {
    let incoming: Int
    let outgoing: Int
}

struct ChatRendererState {
    private(set) var configuration: ChatRendererConfiguration
    private(set) var rows: [ChatRow]
    /// Incoming messages that arrived while the reader was scrolled up.
    private(set) var unseenCount = 0
    /// True from a scroll to the newest message until the reader drags away, so a reply that lands
    /// while that scroll animates, or while layout settles just short of the bottom, is still followed.
    private var followingLatest = false
    /// Incoming messages followed since that scroll began, counted as unseen if the reader drags away first.
    private var followedIncoming = 0

    /// Last measured height in points, by message ID.
    private var heights: [String: CGFloat] = [:]
    /// Message IDs by absolute index, kept across windows so placeholders reuse measured heights.
    private var idsByIndex: [Int: String] = [:]
    private var lastReadID: String?
    private var loadOlderSent = false
    private var windowRequested = false
    private var pendingOpen: (message: String, attachment: String)?

    init(node: NativeUINode) {
        configuration = ChatRendererConfiguration(node: node)
        rows = ChatLayout.rows(configuration)
        trackIndices(configuration)
    }

    mutating func serverPublished(_ tree: NativeUITree) -> ChatArrivals? {
        guard let node = Self.findNode(id: configuration.nodeID, in: tree.root) else { return nil }
        let previous = configuration
        let next = ChatRendererConfiguration(node: node)
        configuration = next
        rows = ChatLayout.rows(next)
        loadOlderSent = false
        windowRequested = false
        if let lastReadID, !next.messages.contains(where: { $0.id == lastReadID }) { self.lastReadID = nil }
        trackIndices(next)

        let newestPublished = !next.windowed || next.windowTo == next.count - 1
        guard let previousNewest = previous.messages.last?.id,
              let index = next.messages.firstIndex(where: { $0.id == previousNewest }),
              newestPublished else { return nil }
        let arrived = next.messages[(index + 1)...]
        return ChatArrivals(
            incoming: arrived.filter { !next.isOutgoing($0) }.count,
            outgoing: arrived.filter { next.isOutgoing($0) }.count
        )
    }

    /// Older history arriving in windowed mode moves every known index by the same amount.
    private mutating func trackIndices(_ configuration: ChatRendererConfiguration) {
        guard configuration.windowed else {
            idsByIndex = [:]
            return
        }
        if let first = configuration.messages.first,
           let known = idsByIndex.first(where: { $0.value == first.id })?.key {
            let shift = configuration.windowFrom - known
            if shift != 0 {
                idsByIndex = Dictionary(uniqueKeysWithValues: idsByIndex.map { ($0.key + shift, $0.value) })
            }
        }
        for (position, message) in configuration.messages.enumerated() {
            idsByIndex[configuration.windowFrom + position] = message.id
        }
    }

    mutating func measured(_ id: String, height: CGFloat) { heights[id] = height }

    func placeholderHeight(_ index: Int) -> CGFloat? { idsByIndex[index].flatMap { heights[$0] } }

    mutating func cameToBottom() {
        unseenCount = 0
        followedIncoming = 0
    }

    mutating func readerScrolled() {
        if followingLatest { unseenCount += followedIncoming }
        followingLatest = false
        followedIncoming = 0
    }

    mutating func followLatest() { followingLatest = true }

    /// Whether `arrivals` should scroll to the newest message; otherwise new incoming messages count as unseen.
    mutating func scrollsToLatest(after arrivals: ChatArrivals, atBottom: Bool) -> Bool {
        if arrivals.outgoing > 0 || ((atBottom || followingLatest) && arrivals.incoming > 0) {
            followingLatest = true
            followedIncoming += arrivals.incoming
            return true
        }
        unseenCount += arrivals.incoming
        return false
    }

    /// The read event for the newest incoming message among `fullyVisible`, when it is newer
    /// than the last one reported.
    mutating func read(fullyVisible: Set<String>, foreground: Bool) -> ChatRendererEvent? {
        guard configuration.onRead != 0, foreground else { return nil }
        let messages = configuration.messages
        guard let newest = messages.lastIndex(where: { fullyVisible.contains($0.id) && !configuration.isOutgoing($0) })
        else { return nil }
        let reported = messages.firstIndex { $0.id == lastReadID } ?? -1
        guard newest > reported else { return nil }
        lastReadID = messages[newest].id
        return .text(callbackId: configuration.onRead, nodeId: configuration.nodeID, text: messages[newest].id)
    }

    mutating func reachedOldest() -> ChatRendererEvent? {
        guard configuration.onLoadOlder != 0, configuration.hasOlder, !loadOlderSent else { return nil }
        loadOlderSent = true
        return .press(callbackId: configuration.onLoadOlder, nodeId: configuration.nodeID)
    }

    mutating func visible(low: Int, high: Int) -> ChatRendererEvent? {
        guard configuration.onWindowChange != 0, !windowRequested,
              let window = ChatLayout.window(for: configuration, low: low, high: high) else { return nil }
        windowRequested = true
        return .text(callbackId: configuration.onWindowChange, nodeId: configuration.nodeID, text: "\(window.from),\(window.to)")
    }

    func retry(_ message: ChatMessage) -> ChatRendererEvent? {
        guard configuration.onRetry != 0, message.failed else { return nil }
        return .text(callbackId: configuration.onRetry, nodeId: configuration.nodeID, text: message.id)
    }

    func action(_ action: ChatAction, on message: ChatMessage) -> ChatRendererEvent? {
        guard action.onSelect != 0 else { return nil }
        return .text(callbackId: action.onSelect, nodeId: configuration.nodeID, text: message.id)
    }

    /// Opening a file with no local copy asks PHP for it, and opens it once it is published.
    mutating func requestFile(_ attachment: ChatAttachment, in message: ChatMessage) -> ChatRendererEvent? {
        guard attachment.path.isEmpty, attachment.onOpen != 0 else { return nil }
        pendingOpen = (message.id, attachment.id)
        return .text(callbackId: attachment.onOpen, nodeId: configuration.nodeID, text: attachment.id)
    }

    mutating func takeArrivedFile() -> ChatAttachment? {
        guard let pendingOpen,
              let attachment = configuration.messages.first(where: { $0.id == pendingOpen.message })?
                .attachments.first(where: { $0.id == pendingOpen.attachment }),
              !attachment.path.isEmpty else { return nil }
        self.pendingOpen = nil
        return attachment
    }

    private static func findNode(id: Int, in node: NativeUINode) -> NativeUINode? {
        if node.id == id { return node }
        for child in node.children {
            if let found = findNode(id: id, in: child) { return found }
        }
        return nil
    }
}

struct ChatRenderer: View {
    @ObservedObject private var themeStore = NativeUITheme.shared
    @ObservedObject private var bridge = NativeUIBridge.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var state: ChatRendererState
    @State private var position = ScrollPosition(idType: String.self)
    @State private var atBottom = true
    @State private var visibleIndices: [String: Int] = [:]
    @State private var fullyVisible: Set<String> = []
    @State private var olderVisible = false
    @State private var lastReadSentAt = Date.distantPast
    @State private var readRetryScheduled = false
    @State private var openFile: URL?
    private let events: ChatRendererEvents

    init(node: NativeUINode, events: ChatRendererEvents = .native) {
        _state = State(initialValue: ChatRendererState(node: node))
        self.events = events
    }

    var body: some View {
        FirstlightChatControl(
            state: state,
            tokens: themeStore.resolve(for: colorScheme),
            position: $position,
            onAtBottomChange: { value in
                atBottom = value
                if value { state.cameToBottom() }
            },
            onRowVisibility: rowVisibility,
            onMeasured: { id, height in state.measured(id, height: height) },
            onReaderScrolled: { state.readerScrolled() },
            onJumpToLatest: {
                state.followLatest()
                withAnimation { position.scrollTo(edge: .bottom) }
            },
            onRetry: { message in state.retry(message).map(events.send) },
            onAction: { action, message in state.action(action, on: message).map(events.send) },
            onOpenFile: { attachment, message in
                if !attachment.path.isEmpty {
                    openFile = URL(fileURLWithPath: attachment.path)
                } else if let event = state.requestFile(attachment, in: message) {
                    events.send(event)
                }
            },
            openFile: $openFile
        )
        .onReceive(bridge.$currentTree.compactMap { $0 }) { tree in
            if let arrivals = state.serverPublished(tree), state.scrollsToLatest(after: arrivals, atBottom: atBottom) {
                withAnimation { position.scrollTo(edge: .bottom) }
                if arrivals.incoming > 0, arrivals.outgoing == 0, let message = state.configuration.messages.last {
                    AccessibilityNotification.Announcement(spokenMessage(message)).post()
                }
            }
            if let file = state.takeArrivedFile() { openFile = URL(fileURLWithPath: file.path) }
            reportVisibility()
        }
        .onChange(of: state.configuration.scrollTo, initial: true) { _, target in
            guard !target.isEmpty else { return }
            state.readerScrolled()
            withAnimation { position.scrollTo(id: "m:\(target)", anchor: .center) }
        }
        .onChange(of: scenePhase) { _, _ in reportVisibility() }
        // Announced once when it appears, as Android's polite live region does.
        .onChange(of: state.configuration.typingText) { previous, text in
            if previous.isEmpty, !text.isEmpty { AccessibilityNotification.Announcement(text).post() }
        }
    }

    private func rowVisibility(_ row: ChatRow, _ visible: Bool?, _ fully: Bool?) {
        switch row {
        case let .message(message, index, _, _, _, _):
            if let visible { visibleIndices[row.id] = visible ? index : nil }
            if let fully {
                if fully { fullyVisible.insert(message.id) } else { fullyVisible.remove(message.id) }
            }
        case let .placeholder(index):
            if let visible { visibleIndices[row.id] = visible ? index : nil }
        case .older:
            if let visible { olderVisible = visible }
        default:
            return
        }
        reportVisibility()
    }

    private func reportVisibility() {
        if olderVisible, let event = state.reachedOldest() { events.send(event) }
        if let low = visibleIndices.values.min(), let high = visibleIndices.values.max(),
           let event = state.visible(low: low, high: high) {
            events.send(event)
        }
        // At most one read a second; a throttled read is retried once the second is up.
        let wait = 1 - Date().timeIntervalSince(lastReadSentAt)
        guard wait <= 0 else {
            guard !readRetryScheduled else { return }
            readRetryScheduled = true
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(wait))
                readRetryScheduled = false
                reportVisibility()
            }
            return
        }
        guard let event = state.read(fullyVisible: fullyVisible, foreground: scenePhase == .active) else { return }
        lastReadSentAt = Date()
        events.send(event)
    }

    private func spokenMessage(_ message: ChatMessage) -> String {
        [message.authorName.isEmpty ? message.author : message.authorName, message.body, message.photosText]
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }
}
