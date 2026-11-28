import SwiftUI

/// The composer bar: attach menu, a field that grows to `maxLines`, and a send button, with a
/// tray of picked attachments above.
struct FirstlightChatComposerControl: View {
    let state: ChatComposerRendererState
    @Binding var text: String
    let isFocused: FocusState<Bool>.Binding
    let tokens: NativeUITokens
    let onSend: () -> Void
    let onSource: (String) -> Void
    let onRemove: (ChatComposerAttachment) -> Void

    private var configuration: ChatComposerRendererConfiguration { state.configuration }

    var body: some View {
        VStack(spacing: 0) {
            let tray = state.visibleAttachments
            if !tray.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(tray) { attachment in
                            ChatComposerTile(
                                attachment: attachment,
                                configuration: configuration,
                                tokens: tokens,
                                onRemove: { onRemove(attachment) }
                            )
                        }
                    }
                    .padding(.horizontal, 52)
                    .padding(.top, 8)
                }
            }

            HStack(alignment: .bottom, spacing: 6) {
                if !configuration.sources.isEmpty { attachButton }

                TextField(configuration.placeholder, text: $text, axis: .vertical)
                    .lineLimit(1...configuration.maxLines)
                    // The themed border below replaces the system one.
                    .textFieldStyle(.plain)
                    .focused(isFocused)
                    .disabled(configuration.disabled)
                    .foregroundStyle(tokens.onSurface)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .frame(minHeight: 40)
                    .background(tokens.surface, in: RoundedRectangle(cornerRadius: 18, style: .circular))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .circular)
                            .strokeBorder(tokens.onSurfaceVariant.opacity(0.35), lineWidth: 1)
                    }
                    .accessibilityLabel(configuration.label)
                    .accessibilityHint(configuration.accessibilityHint)

                Button(action: onSend) {
                    Image(systemName: "arrow.up")
                        .font(.body.weight(.bold))
                        .foregroundStyle(state.canSend ? tokens.onPrimary : tokens.onSurfaceVariant)
                        .frame(width: 34, height: 34)
                        .background(state.canSend ? tokens.primary : tokens.surfaceVariant, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!state.canSend)
                .accessibilityLabel(configuration.sendLabel)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private var attachButton: some View {
        let icon = Image(systemName: "plus")
            .font(.title3.weight(.medium))
            .foregroundStyle(state.canAttach ? tokens.primary : tokens.onSurfaceVariant)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())

        if configuration.sources.count == 1 {
            Button { onSource(configuration.sources[0]) } label: { icon }
                .buttonStyle(.plain)
                .disabled(!state.canAttach)
                .accessibilityLabel(configuration.attachLabel)
        } else {
            Menu {
                ForEach(configuration.sources, id: \.self) { source in
                    Button(label(for: source), systemImage: symbol(for: source)) { onSource(source) }
                }
            } label: { icon }
                .disabled(!state.canAttach)
                .accessibilityLabel(configuration.attachLabel)
        }
    }

    private func label(for source: String) -> String {
        switch source {
        case "photos": configuration.photoLibraryLabel
        case "camera": configuration.cameraLabel
        default: configuration.browseFilesLabel
        }
    }

    private func symbol(for source: String) -> String {
        switch source {
        case "photos": "photo.on.rectangle"
        case "camera": "camera"
        default: "folder"
        }
    }
}

private struct ChatComposerTile: View {
    let attachment: ChatComposerAttachment
    let configuration: ChatComposerRendererConfiguration
    let tokens: NativeUITokens
    let onRemove: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if attachment.isImage {
                    Color.clear.overlay {
                        AsyncImage(url: URL(fileURLWithPath: attachment.path)) { phase in
                            if let image = phase.image { image.resizable().scaledToFill() }
                        }
                    }
                } else {
                    VStack(spacing: 4) {
                        Image(systemName: chatFileIcon(attachment.mime))
                            .font(.title3)
                            .foregroundStyle(tokens.onSurfaceVariant)
                        Text(attachment.name)
                            .font(.caption2)
                            .lineLimit(1)
                            .foregroundStyle(tokens.onSurface)
                    }
                    .padding(4)
                }
            }
            .frame(width: 64, height: 64)
            .background(tokens.surfaceVariant)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.top, 8)
            .padding(.trailing, 8)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(attachment.name)

            if attachment.onRemove != 0, !configuration.disabled {
                // The visible badge is small; the touch target around it meets 44 points.
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(tokens.surface)
                        .frame(width: 22, height: 22)
                        .background(tokens.onSurface, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .offset(x: 11, y: -11)
                .accessibilityLabel(configuration.removeAttachmentLabel.replacingOccurrences(of: ":name", with: attachment.name))
            }
        }
    }
}
