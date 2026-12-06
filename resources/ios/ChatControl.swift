import QuickLook
import SwiftUI
import UIKit

private let bubbleRadius: CGFloat = 18
private let tailRadius: CGFloat = 4
private let maxGridTiles = 4

/// The transcript: a lazy stack anchored to the bottom, oldest first, so new messages land at
/// the reader's thumb and older history grows upwards without moving what is on screen.
struct FirstlightChatControl: View {
    let state: ChatRendererState
    let tokens: NativeUITokens
    @Binding var position: ScrollPosition
    let onAtBottomChange: (Bool) -> Void
    /// Row, then whether any of it is on screen or whether all of it is; nil when that one did not change.
    let onRowVisibility: (ChatRow, Bool?, Bool?) -> Void
    let onMeasured: (String, CGFloat) -> Void
    let onReaderScrolled: () -> Void
    let onJumpToLatest: () -> Void
    let onRetry: (ChatMessage) -> Void
    let onAction: (ChatAction, ChatMessage) -> Void
    let onOpenFile: (ChatAttachment, ChatMessage) -> Void
    @Binding var openFile: URL?

    @State private var viewer: ChatImageViewerItem?
    /// Until the reader scrolls or a message arrives, the transcript keeps its newest message in view
    /// while the lazy stack replaces its estimated row heights with measured ones.
    @State private var holdsBottom = true

    private var configuration: ChatRendererConfiguration { state.configuration }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(state.rows) { row in
                    rowView(row)
                        .onScrollVisibilityChange(threshold: 0.01) { visible in
                            onRowVisibility(row, visible, nil)
                        }
                        .onScrollVisibilityChange(threshold: 0.95) { fully in
                            onRowVisibility(row, nil, fully)
                        }
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, 8)
        }
        .scrollPosition($position)
        .defaultScrollAnchor(.bottom)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .scrollDismissesKeyboard(.interactively)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.containerSize.height >= geometry.contentSize.height - 40
        } action: { _, atBottom in
            onAtBottomChange(atBottom)
        }
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height } action: { _, _ in
            if holdsBottom, configuration.scrollTo.isEmpty { position.scrollTo(edge: .bottom) }
        }
        .onScrollPhaseChange { _, phase in
            guard phase == .interacting else { return }
            holdsBottom = false
            onReaderScrolled()
        }
        .onChange(of: configuration.messages.last?.id) { holdsBottom = false }
        .onChange(of: configuration.scrollTo) { holdsBottom = false }
        .overlay(alignment: .bottom) {
            if state.unseenCount > 0 { newMessagesPill }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(configuration.label)
        .fullScreenCover(item: $viewer) { item in
            ChatImageViewer(images: item.images, initial: item.initial, closeLabel: configuration.closeLabel)
        }
        .quickLookPreview($openFile)
    }

    @ViewBuilder
    private func rowView(_ row: ChatRow) -> some View {
        switch row {
        case let .message(message, _, outgoing, startsGroup, endsGroup, showsAuthorName):
            ChatMessageRow(
                message: message,
                outgoing: outgoing,
                startsGroup: startsGroup,
                endsGroup: endsGroup,
                showsAuthorName: showsAuthorName,
                configuration: configuration,
                tokens: tokens,
                onRetry: onRetry,
                onAction: onAction,
                onOpenImage: { index in
                    viewer = ChatImageViewerItem(images: message.attachments.filter(\.isImage), initial: index)
                },
                onOpenFile: { onOpenFile($0, message) }
            )
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onMeasured(message.id, $0) }
        case let .day(day):
            ChatDaySeparator(day: day, configuration: configuration, tokens: tokens)
        case let .placeholder(index):
            Color.clear
                .frame(height: max(state.placeholderHeight(index) ?? 0, 56))
                .accessibilityHidden(true)
        case .older:
            ProgressView()
                .tint(tokens.onSurfaceVariant)
                .frame(maxWidth: .infinity)
                .padding(12)
        case .typing:
            ChatTypingRow(text: configuration.typingText, tokens: tokens)
        }
    }

    private var newMessagesPill: some View {
        Button(action: onJumpToLatest) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.down")
                    .font(.subheadline.weight(.semibold))
                Text(configuration.newMessagesLabel)
                    .font(.subheadline.weight(.semibold))
                Text("\(state.unseenCount)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(tokens.onPrimary, in: Capsule())
                    .foregroundStyle(tokens.primary)
            }
            .foregroundStyle(tokens.onPrimary)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(tokens.primary, in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .padding(.bottom, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(configuration.newMessagesLabel), \(state.unseenCount)")
        .accessibilityAddTraits(.isButton)
    }
}

private struct ChatImageViewerItem: Identifiable {
    let id = UUID()
    let images: [ChatAttachment]
    let initial: Int
}

private struct ChatMessageRow: View {
    let message: ChatMessage
    let outgoing: Bool
    let startsGroup: Bool
    let endsGroup: Bool
    let showsAuthorName: Bool
    let configuration: ChatRendererConfiguration
    let tokens: NativeUITokens
    let onRetry: (ChatMessage) -> Void
    let onAction: (ChatAction, ChatMessage) -> Void
    let onOpenImage: (Int) -> Void
    let onOpenFile: (ChatAttachment) -> Void

    @State private var showsTime = false

    private var bubbleColor: Color { outgoing ? tokens.primary : tokens.surfaceVariant }
    private var textColor: Color { outgoing ? tokens.onPrimary : tokens.onSurface }
    private var images: [ChatAttachment] { message.attachments.filter(\.isImage) }
    private var files: [ChatAttachment] { message.attachments.filter { !$0.isImage } }
    private var actions: [ChatAction] { message.actions.compactMap(configuration.action) }
    private var time: String { chatTime(message, configuration) }
    private var hasBody: Bool { !message.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(alignment: outgoing ? .trailing : .leading, spacing: 2) {
            if showsAuthorName {
                Text(message.authorName)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(tokens.onSurfaceVariant)
                    .padding(.leading, 12)
            }

            // Beside the bubble, not in it, so the accent shows against an accent-coloured bubble.
            HStack(alignment: .bottom, spacing: 4) {
                if !message.tick.isEmpty {
                    ChatTick(tick: message.tick, tokens: tokens)
                        .padding(.bottom, 2)
                }
                // The context menu takes long presses on the image and file buttons inside the bubble too.
                bubble
                    .onTapGesture { withAnimation(.snappy) { showsTime.toggle() } }
                    .contextMenu { menu }
            }
            .frame(maxWidth: 300, alignment: outgoing ? .trailing : .leading)

            if showsTime {
                Text(time)
                    .font(.caption2)
                    .foregroundStyle(tokens.onSurfaceVariant)
                    .padding(.horizontal, 4)
            }

            if message.failed {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(tokens.destructive)
                    Text(configuration.notSentLabel)
                        .foregroundStyle(tokens.destructive)
                    if configuration.onRetry != 0 {
                        Button(configuration.retryLabel) { onRetry(message) }
                            .foregroundStyle(tokens.primary)
                            .frame(minHeight: 44)
                    }
                }
                .font(.caption.weight(.medium))
            } else if !message.statusLine.isEmpty {
                Text(message.statusLine)
                    .font(.caption2)
                    .foregroundStyle(tokens.onSurfaceVariant)
                    .padding(.horizontal, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: outgoing ? .trailing : .leading)
        .padding(.horizontal, 12)
        .padding(.top, startsGroup ? 8 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityActions { accessibilityActions }
    }

    private var bubble: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !images.isEmpty {
                ChatImageGrid(images: images, tokens: tokens, onOpen: onOpenImage)
            }
            ForEach(files) { file in
                ChatFileRow(attachment: file, configuration: configuration, color: textColor) { onOpenFile(file) }
            }
            if hasBody {
                Text(message.body)
                    .foregroundStyle(textColor)
                    .textSelection(.disabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
            }
        }
        .background(bubbleColor)
        .clipShape(shape)
        .contentShape(.contextMenuPreview, shape)
    }

    /// The tail corner sits at the bottom of the group's newest bubble, on the author's side.
    private var shape: UnevenRoundedRectangle {
        let joinedAbove = !startsGroup
        return outgoing
            ? UnevenRoundedRectangle(
                topLeadingRadius: bubbleRadius,
                bottomLeadingRadius: bubbleRadius,
                bottomTrailingRadius: tailRadius,
                topTrailingRadius: joinedAbove ? tailRadius : bubbleRadius,
                style: .continuous
            )
            : UnevenRoundedRectangle(
                topLeadingRadius: joinedAbove ? tailRadius : bubbleRadius,
                bottomLeadingRadius: tailRadius,
                bottomTrailingRadius: bubbleRadius,
                topTrailingRadius: bubbleRadius,
                style: .continuous
            )
    }

    @ViewBuilder
    private var menu: some View {
        if hasBody {
            Button(configuration.copyLabel, systemImage: "doc.on.doc") { UIPasteboard.general.string = message.body }
        }
        ForEach(actions) { action in
            if action.icon.isEmpty {
                Button(action.label, role: action.destructive ? .destructive : nil) { onAction(action, message) }
            } else {
                Button(role: action.destructive ? .destructive : nil) { onAction(action, message) } label: {
                    Label { Text(action.label) } icon: { NativeIcon.image(action.icon) }
                }
            }
        }
        if message.failed, configuration.onRetry != 0 {
            Button(configuration.retryLabel, systemImage: "arrow.clockwise") { onRetry(message) }
        }
    }

    @ViewBuilder
    private var accessibilityActions: some View {
        if hasBody {
            Button(configuration.copyLabel) { UIPasteboard.general.string = message.body }
        }
        ForEach(actions) { action in
            Button(action.label) { onAction(action, message) }
        }
        if message.failed, configuration.onRetry != 0 {
            Button(configuration.retryLabel) { onRetry(message) }
        }
        ForEach(Array(message.attachments.enumerated()), id: \.element.id) { offset, attachment in
            Button(configuration.openAttachmentLabel.replacingOccurrences(of: ":name", with: attachment.name.isEmpty ? attachment.id : attachment.name)) {
                if attachment.isImage {
                    onOpenImage(message.attachments.prefix(offset).filter(\.isImage).count)
                } else {
                    onOpenFile(attachment)
                }
            }
        }
    }

    private var spoken: String {
        var parts = [outgoing ? configuration.youLabel : (message.authorName.isEmpty ? message.author : message.authorName)]
        if hasBody { parts.append(message.body) }
        if !message.photosText.isEmpty { parts.append(message.photosText) }
        parts += files.map { chatFileText($0, configuration) }
        parts.append(time)
        if message.failed {
            parts.append(configuration.notSentLabel)
        } else if !message.statusLine.isEmpty {
            parts.append(message.statusLine)
        } else if !message.tickLabel.isEmpty {
            parts.append(message.tickLabel)
        }
        return parts.joined(separator: ", ")
    }
}

/// One grey tick once sent, two once delivered, two in the accent once read. VoiceOver reads the row's status instead.
private struct ChatTick: View {
    let tick: String
    let tokens: NativeUITokens

    var body: some View {
        HStack(spacing: -6) {
            Image(systemName: "checkmark")
            if tick != "sent" { Image(systemName: "checkmark") }
        }
        .font(.caption2.weight(.bold))
        .foregroundStyle(tick == "read" ? tokens.primary : tokens.onSurfaceVariant)
        .accessibilityHidden(true)
    }
}

private struct ChatImageGrid: View {
    let images: [ChatAttachment]
    let tokens: NativeUITokens
    let onOpen: (Int) -> Void

    var body: some View {
        if images.count == 1 {
            ChatImageTile(image: images[0], tokens: tokens) { onOpen(0) }
                .aspectRatio(min(max(images[0].aspectRatio ?? 1, 0.5), 2), contentMode: .fit)
                .frame(width: 240)
        } else {
            let shown = Array(images.prefix(maxGridTiles))
            Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                ForEach(Array(stride(from: 0, to: shown.count, by: 2)), id: \.self) { start in
                    GridRow {
                        ForEach(start..<min(start + 2, shown.count), id: \.self) { index in
                            ChatImageTile(image: shown[index], tokens: tokens) { onOpen(index) }
                                .frame(width: 119, height: 119)
                                .overlay {
                                    let extra = images.count - maxGridTiles
                                    if index == maxGridTiles - 1, extra > 0 {
                                        // Fixed scrim so the count reads on any photo, in either theme.
                                        Color.black.opacity(0.45)
                                        Text("+\(extra)")
                                            .font(.title2.weight(.semibold))
                                            .foregroundStyle(.white)
                                    }
                                }
                        }
                    }
                }
            }
        }
    }
}

private struct ChatImageTile: View {
    let image: ChatAttachment
    let tokens: NativeUITokens
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            Rectangle()
                .fill(tokens.onSurfaceVariant.opacity(0.25))
                .overlay {
                    AsyncImage(url: image.imageURL) { phase in
                        if let loaded = phase.image {
                            loaded.resizable().scaledToFill()
                        }
                    }
                }
                .overlay {
                    if image.progress >= 0 {
                        ProgressView(value: image.progress)
                            .progressViewStyle(.circular)
                            .tint(.white)
                    }
                }
                .clipped()
        }
        .buttonStyle(.plain)
        .accessibilityHidden(true)
    }
}

private struct ChatFileRow: View {
    let attachment: ChatAttachment
    let configuration: ChatRendererConfiguration
    let color: Color
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                ZStack {
                    if attachment.progress >= 0 {
                        ProgressView(value: attachment.progress)
                            .progressViewStyle(.circular)
                            .tint(color)
                    } else {
                        Image(systemName: chatFileIcon(attachment.mime))
                            .font(.title2)
                    }
                }
                .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(attachment.name.isEmpty ? attachment.id : attachment.name)
                        .font(.subheadline)
                        .lineLimit(2)
                    if attachment.size > 0 {
                        Text(chatFileSize(attachment.size))
                            .font(.caption2)
                            .opacity(0.75)
                    }
                }
            }
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHidden(true)
    }
}

func chatFileIcon(_ mime: String) -> String {
    if mime == "application/pdf" { return "doc.richtext" }
    if mime.hasPrefix("audio/") { return "waveform" }
    if mime.hasPrefix("video/") { return "film" }
    if mime.hasPrefix("text/") { return "doc.text" }
    if mime.contains("zip") || mime.contains("compressed") { return "doc.zipper" }
    return "doc"
}

func chatFileSize(_ size: Int) -> String {
    Int64(size).formatted(.byteCount(style: .file))
}

func chatFileText(_ attachment: ChatAttachment, _ configuration: ChatRendererConfiguration) -> String {
    guard attachment.accessibilityLabel.isEmpty else { return attachment.accessibilityLabel }
    return configuration.fileLabel
        .replacingOccurrences(of: ":name", with: attachment.name.isEmpty ? attachment.id : attachment.name)
        .replacingOccurrences(of: ":size", with: attachment.size > 0 ? chatFileSize(attachment.size) : "")
        .trimmingCharacters(in: CharacterSet(charactersIn: ", "))
}

func chatTime(_ message: ChatMessage, _ configuration: ChatRendererConfiguration) -> String {
    var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: configuration.locale)
    style.timeZone = configuration.timeZone
    return message.date.formatted(style)
}

func chatDay(_ day: DateComponents, _ configuration: ChatRendererConfiguration) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = configuration.timeZone
    guard let date = calendar.date(from: day) else { return "" }
    var style = Date.FormatStyle(date: .abbreviated, time: .omitted, locale: configuration.locale)
    style.timeZone = configuration.timeZone
    return date.formatted(style)
}

private struct ChatDaySeparator: View {
    let day: DateComponents
    let configuration: ChatRendererConfiguration
    let tokens: NativeUITokens

    var body: some View {
        Text(chatDay(day, configuration))
            .font(.caption.weight(.medium))
            .foregroundStyle(tokens.onSurfaceVariant)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct ChatTypingRow: View {
    let text: String
    let tokens: NativeUITokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            // The system effect pulses the dots in turn. It keeps running under Reduce Motion
            // unless told otherwise, so hold it still there, as Android does.
            Image(systemName: "ellipsis")
                .font(.title3.weight(.bold))
                .foregroundStyle(tokens.onSurfaceVariant)
                .symbolEffect(.variableColor.iterative.dimInactiveLayers, options: .repeating, isActive: !reduceMotion)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(tokens.surfaceVariant, in: RoundedRectangle(cornerRadius: bubbleRadius, style: .continuous))
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(tokens.onSurfaceVariant)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

private struct ChatImageViewer: View {
    let images: [ChatAttachment]
    let closeLabel: String
    @State private var page: Int
    @Environment(\.dismiss) private var dismiss

    init(images: [ChatAttachment], initial: Int, closeLabel: String) {
        self.images = images
        self.closeLabel = closeLabel
        _page = State(initialValue: min(max(initial, 0), max(images.count - 1, 0)))
    }

    var body: some View {
        // Fixed black stage, as the system Photos viewer uses in either theme.
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            TabView(selection: $page) {
                ForEach(Array(images.enumerated()), id: \.element.id) { index, image in
                    ChatZoomableImage(image: image).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: images.count > 1 ? .automatic : .never))
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.5), in: Circle())
            }
            .accessibilityLabel(closeLabel)
            .padding(16)
        }
        // The conversation stays in the window behind the cover; keep VoiceOver out of it.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

private struct ChatZoomableImage: View {
    let image: ChatAttachment
    @State private var scale: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        AsyncImage(url: image.imageURL) { phase in
            if let loaded = phase.image {
                loaded.resizable().scaledToFit()
            } else {
                ProgressView().tint(.white)
            }
        }
        .scaleEffect(min(max(scale * pinch, 1), 4))
        .gesture(
            MagnifyGesture()
                .updating($pinch) { value, pinch, _ in pinch = value.magnification }
                .onEnded { value in scale = min(max(scale * value.magnification, 1), 4) }
        )
        .onTapGesture(count: 2) { withAnimation { scale = scale > 1 ? 1 : 2 } }
        .accessibilityLabel(image.accessibilityLabel.isEmpty ? image.name : image.accessibilityLabel)
        .accessibilityAddTraits(.isImage)
    }
}
