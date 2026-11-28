import PhotosUI
import SwiftUI
import UIKit

struct ChatComposerAttachment: Equatable, Identifiable {
    let path: String
    let name: String
    let mime: String
    let size: Int
    let isImage: Bool
    let onRemove: Int

    var id: String { path }
}

struct ChatComposerRendererConfiguration: Equatable {
    var nodeID: Int
    var value: String
    var label: String
    var placeholder: String
    var disabled: Bool
    var maxLines: Int
    var syncMode: String
    var debounceMilliseconds: Int
    var sources: [String]
    var attachments: [ChatComposerAttachment]
    var accessibilityHint: String
    var onChange: Int
    var onSend: Int
    var onAttach: Int
    var onTyping: Int
    var sendLabel: String
    var attachLabel: String
    var removeAttachmentLabel: String
    var photoLibraryLabel: String
    var cameraLabel: String
    var browseFilesLabel: String

    init(node: NativeUINode) {
        let props = node.props
        nodeID = node.id
        value = props.getString("value")
        let accessibilityLabel = props.getString("a11y_label")
        label = accessibilityLabel.isEmpty ? props.getString("label") : accessibilityLabel
        placeholder = props.getString("placeholder")
        disabled = props.getBool("disabled")
        maxLines = max(props.getInt("max_lines", default: 6), 1)
        syncMode = props.getString("sync_mode", default: "live")
        debounceMilliseconds = max(props.getInt("debounce_ms", default: 300), 50)
        sources = props.getStringList("attach_sources")
        attachments = Self.parseAttachments(props.getString("attachments_json", default: "[]"))
        accessibilityHint = props.getString("a11y_hint")
        onChange = props.getCallbackId("on_change")
        onSend = props.getCallbackId("on_send")
        onAttach = props.getCallbackId("on_attach")
        onTyping = props.getCallbackId("on_typing")
        sendLabel = props.getString("send_label", default: "Send")
        attachLabel = props.getString("attach_label", default: "Attach")
        removeAttachmentLabel = props.getString("remove_attachment_label", default: "Remove :name")
        photoLibraryLabel = props.getString("photo_library_label", default: "Photo Library")
        cameraLabel = props.getString("camera_label", default: "Camera")
        browseFilesLabel = props.getString("browse_files_label", default: "Browse Files")
    }

    static func parseAttachments(_ json: String) -> [ChatComposerAttachment] {
        guard let data = json.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return array.map { item in
            ChatComposerAttachment(
                path: item["path"] as? String ?? "",
                name: item["name"] as? String ?? "",
                mime: item["mime"] as? String ?? "",
                size: (item["size"] as? NSNumber)?.intValue ?? 0,
                isImage: item["kind"] as? String == "image",
                onRemove: (item["on_remove"] as? NSNumber)?.intValue ?? 0
            )
        }
    }
}

enum ChatComposerRendererEvent: Equatable {
    case press(callbackId: Int, nodeId: Int)
    case text(callbackId: Int, nodeId: Int, text: String)
}

struct ChatComposerRendererEvents {
    let send: @MainActor (ChatComposerRendererEvent) -> Void

    static let native = ChatComposerRendererEvents { event in
        switch event {
        case let .press(callbackId, nodeId):
            NativeUIBridge.sendPressEvent(callbackId, nodeId: nodeId)
        case let .text(callbackId, nodeId, text):
            NativeUIBridge.sendTextChangeEvent(callbackId, nodeId: nodeId, text: text)
        }
    }
}

struct ChatComposerRendererState {
    static let typingInterval: TimeInterval = 3

    private(set) var configuration: ChatComposerRendererConfiguration
    var draft: String
    /// Tray tiles hidden after a removal, until PHP publishes the tray again.
    private(set) var hiddenPaths: Set<String> = []
    private(set) var lastCommitted: String
    private var focused = false
    private var lastTypingAt = Date.distantPast
    private let clock: () -> Date

    init(node: NativeUINode, clock: @escaping () -> Date = Date.init) {
        configuration = ChatComposerRendererConfiguration(node: node)
        draft = configuration.value
        lastCommitted = configuration.value
        self.clock = clock
    }

    var visibleAttachments: [ChatComposerAttachment] {
        configuration.attachments.filter { !hiddenPaths.contains($0.path) }
    }

    /// Send follows the native draft, so it is right before a debounced value reaches PHP.
    var canSend: Bool {
        !configuration.disabled && configuration.onSend != 0
            && (!draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !visibleAttachments.isEmpty)
    }

    var canAttach: Bool { !configuration.disabled && configuration.onAttach != 0 && !configuration.sources.isEmpty }

    /// Called after `draft` changed from the field.
    mutating func userChanged(previous: String) -> [ChatComposerRendererEvent] {
        guard !configuration.disabled, draft != previous else { return [] }
        var events: [ChatComposerRendererEvent] = []
        if configuration.onTyping != 0, !draft.isEmpty, clock().timeIntervalSince(lastTypingAt) >= Self.typingInterval {
            lastTypingAt = clock()
            events.append(.press(callbackId: configuration.onTyping, nodeId: configuration.nodeID))
        }
        if configuration.syncMode == "live", let flush = flush() { events.append(flush) }
        return events
    }

    mutating func focusChanged(_ value: Bool) -> ChatComposerRendererEvent? {
        focused = value
        return value ? nil : flush()
    }

    mutating func flush() -> ChatComposerRendererEvent? {
        guard draft != lastCommitted else { return nil }
        lastCommitted = draft
        guard configuration.onChange != 0 else { return nil }
        return .text(callbackId: configuration.onChange, nodeId: configuration.nodeID, text: draft)
    }

    /// The final draft first, then the send press, so PHP reads the text it is sending.
    mutating func send() -> [ChatComposerRendererEvent] {
        guard canSend else { return [] }
        return [flush(), .press(callbackId: configuration.onSend, nodeId: configuration.nodeID)].compactMap { $0 }
    }

    func picked(_ path: String) -> ChatComposerRendererEvent? {
        guard configuration.onAttach != 0, !configuration.disabled else { return nil }
        return .text(callbackId: configuration.onAttach, nodeId: configuration.nodeID, text: path)
    }

    mutating func remove(_ attachment: ChatComposerAttachment) -> ChatComposerRendererEvent? {
        guard attachment.onRemove != 0, !configuration.disabled else { return nil }
        hiddenPaths.insert(attachment.path)
        return .press(callbackId: attachment.onRemove, nodeId: configuration.nodeID)
    }

    mutating func serverPublished(_ tree: NativeUITree) {
        guard let node = Self.findNode(id: configuration.nodeID, in: tree.root) else { return }
        let published = ChatComposerRendererConfiguration(node: node)
        configuration = published
        hiddenPaths = []
        // A sent draft is cleared even while the field keeps focus, unless typing has moved on since.
        if !focused || draft == lastCommitted {
            draft = published.value
            lastCommitted = published.value
        }
    }

    private static func findNode(id: Int, in node: NativeUINode) -> NativeUINode? {
        if node.id == id { return node }
        for child in node.children {
            if let found = findNode(id: id, in: child) { return found }
        }
        return nil
    }
}

struct ChatComposerRenderer: View {
    private let validationNodeID: Int
    @ObservedObject private var themeStore = NativeUITheme.shared
    @ObservedObject private var bridge = NativeUIBridge.shared
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var focused: Bool
    @State private var state: ChatComposerRendererState
    @State private var focusToken = UUID()
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showPhotos = false
    @State private var showCamera = false
    @State private var showFiles = false
    private let events: ChatComposerRendererEvents

    init(node: NativeUINode, events: ChatComposerRendererEvents = .native) {
        validationNodeID = node.id
        _state = State(initialValue: ChatComposerRendererState(node: node))
        self.events = events
    }

    var body: some View {
        FirstlightChatComposerControl(
            state: state,
            text: $state.draft,
            isFocused: $focused,
            tokens: themeStore.resolve(for: colorScheme),
            onSend: { state.send().forEach(events.send) },
            onSource: open,
            onRemove: { attachment in state.remove(attachment).map(events.send) }
        )
        .onChange(of: state.draft) { previous, _ in
            state.userChanged(previous: previous).forEach(events.send)
        }
        .onChange(of: focused) { _, value in
            // Core resigns the keyboard on any tap outside the focused field, Send included.
            KeyboardFocusPolicy.firstlightFieldFocusChanged(value, token: focusToken, keepsFocus: true) {
                if let event = state.flush() { events.send(event) }
            }
            if let event = state.focusChanged(value) { events.send(event) }
        }
        .onDisappear { KeyboardFocusPolicy.fieldBlurred(focusToken) }
        .task(id: state.draft) {
            guard state.configuration.syncMode == "debounce" else { return }
            try? await Task.sleep(for: .milliseconds(state.configuration.debounceMilliseconds))
            if !Task.isCancelled, let event = state.flush() { events.send(event) }
        }
        .photosPicker(isPresented: $showPhotos, selection: $photoItems, maxSelectionCount: 10, matching: .images)
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            photoItems = []
            Task { await attach(items) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            ChatCameraPicker { image in
                showCamera = false
                if let path = MediaTempFileWriter.writeJPEG(image) { state.picked(path).map(events.send) }
            } onCancel: {
                showCamera = false
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            guard case let .success(urls) = result else { return }
            for url in urls {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let path = MediaTempFileWriter.copy(url) { state.picked(path).map(events.send) }
            }
        }
        .firstlightValidationAlert(nodeID: validationNodeID)
        .onReceive(bridge.$currentTree.compactMap { $0 }) { tree in
            state.serverPublished(tree)
        }
    }

    private func open(_ source: String) {
        switch source {
        case "photos": showPhotos = true
        case "camera": showCamera = true
        case "files": showFiles = true
        default: break
        }
    }

    @MainActor
    private func attach(_ items: [PhotosPickerItem]) async {
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data),
                  let path = MediaTempFileWriter.writeJPEG(image) else { continue }
            state.picked(path).map(events.send)
        }
    }
}

private struct ChatCameraPicker: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onImage: onImage, onCancel: onCancel) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onImage: (UIImage) -> Void
        let onCancel: () -> Void

        init(onImage: @escaping (UIImage) -> Void, onCancel: @escaping () -> Void) {
            self.onImage = onImage
            self.onCancel = onCancel
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onCancel() }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage { onImage(image) } else { onCancel() }
        }
    }
}
