import SwiftUI

enum SelectPresentation {
    static func filteredIndices(labels: [String], query: String) -> [Int] {
        guard !query.isEmpty else { return Array(labels.indices) }

        return labels.indices.filter { index in
            labels[index].localizedCaseInsensitiveContains(query)
        }
    }
}

struct FirstlightSelectTokens {
    let foreground: Color
    let secondary: Color
    let outline: Color
    let accent: Color
    let error: Color

    static func from(theme: NativeUITokens) -> Self {
        Self(
            foreground: theme.onSurface,
            secondary: theme.onSurfaceVariant,
            outline: theme.onSurfaceVariant.opacity(0.55),
            accent: theme.primary,
            error: theme.destructive
        )
    }
}

/// The system menu of a Select chip's options. SwiftUI's `Menu` opens on
/// touch down, so a drag that started on a chip opened the menu instead of
/// scrolling a Chip Bar, and on iOS 27 it drew past the bar's clipping. This
/// clear UIKit button sits over the SwiftUI-drawn chip and takes no touches
/// itself: a SwiftUI tap, which gives way to a scroll, opens its menu, as
/// does VoiceOver's activate.
struct FirstlightSelectMenuButton: UIViewRepresentable {
    struct Option: Equatable {
        let title: String
        let selected: Bool
        let enabled: Bool
    }

    /// Lets the tap that SwiftUI recognises reach the UIKit button.
    final class Handle {
        fileprivate weak var button: UIButton?

        func open() {
            guard let button, button.isEnabled else { return }
            button.performPrimaryAction()
        }
    }

    let handle: Handle
    let options: [Option]
    let enabled: Bool
    let accessibilityLabel: String
    let accessibilityValue: String
    let accessibilityHint: String
    let onSelection: (Int) -> Void

    func makeUIView(context: Context) -> MenuButton {
        let button = MenuButton(type: .custom)
        button.showsMenuAsPrimaryAction = true
        button.isUserInteractionEnabled = false
        button.isAccessibilityElement = true
        button.accessibilityTraits = .button
        handle.button = button
        return button
    }

    /// Exactly the chip it covers.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: MenuButton, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions()
    }

    func updateUIView(_ button: MenuButton, context: Context) {
        handle.button = button
        button.isEnabled = enabled
        button.accessibilityLabel = accessibilityLabel
        button.accessibilityValue = accessibilityValue
        button.accessibilityHint = accessibilityHint.isEmpty ? nil : accessibilityHint
        button.menu = UIMenu(children: options.indices.map { index in
            let option = options[index]
            return UIAction(
                title: option.title,
                attributes: option.enabled ? [] : .disabled,
                state: option.selected ? .on : .off
            ) { _ in onSelection(index) }
        })
    }

    final class MenuButton: UIButton {
        override func accessibilityActivate() -> Bool {
            guard isEnabled else { return false }
            performPrimaryAction()
            return true
        }
    }
}

struct FirstlightSelectField: View {
    @State private var searchPresented = false
    @State private var searchQuery = ""
    @State private var menuHandle = FirstlightSelectMenuButton.Handle()
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let labels: [String]
    let values: [String]
    let optionEnabled: [Bool]
    let selectedValues: [String]
    let searchEnabled: Bool
    let disabled: Bool
    let awaitingPublication: Bool
    let label: String
    let placeholder: String
    let helper: String
    let error: String
    let required: Bool
    let tokens: FirstlightSelectTokens
    let accessibilityLabel: String
    let accessibilityHint: String
    let doneLabel: String
    let onSelection: (Int) -> Void
    var chip = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !label.isEmpty && !chip {
                HStack(spacing: 2) {
                    Text(label)
                        .fixedSize(horizontal: false, vertical: true)
                    if required {
                        Text("*").accessibilityHidden(true)
                    }
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(tokens.foreground)
            }

            trigger
                .firstlightValidationFocusTarget()

            let supportingText = error.isEmpty ? helper : error
            if !supportingText.isEmpty {
                Text(supportingText)
                    .font(.footnote)
                    .foregroundStyle(error.isEmpty ? tokens.secondary : tokens.error)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(error.isEmpty ? supportingText : "Error: \(supportingText)")
            }
        }
        .opacity(disabled ? 0.6 : 1)
        .sheet(isPresented: $searchPresented, onDismiss: { searchQuery = "" }) {
            searchableSheet
        }
    }

    @ViewBuilder
    private var trigger: some View {
        if searchEnabled {
            Button {
                searchPresented = true
            } label: {
                triggerLabel
            }
            .buttonStyle(.plain)
            .disabled(disabled)
            .accessibilityLabel(groupAccessibilityLabel)
            .accessibilityValue(selectedLabel ?? placeholder)
            .accessibilityHint(accessibilityHint)
        } else if chip {
            // See `FirstlightSelectMenuButton` for why a chip is not a `Menu`.
            triggerLabel
                .accessibilityHidden(true)
                .overlay {
                    FirstlightSelectMenuButton(
                        handle: menuHandle,
                        options: labels.indices.map { index in
                            FirstlightSelectMenuButton.Option(
                                title: labels[index],
                                selected: isSelected(index),
                                enabled: isOptionEnabled(index)
                            )
                        },
                        enabled: !disabled,
                        accessibilityLabel: groupAccessibilityLabel,
                        accessibilityValue: selectedLabel ?? placeholder,
                        accessibilityHint: accessibilityHint,
                        onSelection: select
                    )
                    .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .onTapGesture { menuHandle.open() }
        } else {
            Menu {
                menuItems
            } label: {
                triggerLabel
            }
            .buttonStyle(.plain)
            .disabled(disabled)
            .accessibilityLabel(groupAccessibilityLabel)
            .accessibilityValue(selectedLabel ?? placeholder)
            .accessibilityHint(accessibilityHint)
        }
    }

    @ViewBuilder
    private var menuItems: some View {
        ForEach(labels.indices, id: \.self) { index in
            Button {
                select(index)
            } label: {
                if isSelected(index) {
                    Label(labels[index], systemImage: "checkmark")
                } else {
                    Text(labels[index])
                }
            }
            .disabled(!isOptionEnabled(index))
        }
    }

    @ViewBuilder
    private var triggerLabel: some View {
        // At accessibility sizes a chip's label, value and chevron cannot share
        // one line without breaking words, so they stack.
        let stack = chip && dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: chip ? 8 : 12))
        let row = stack {
            if chip && !label.isEmpty {
                Text(required ? "\(label) *" : label).foregroundStyle(tokens.secondary)
            }
            Text(selectedLabel ?? placeholder)
                .font(.body)
                .foregroundStyle(selectedLabel == nil ? tokens.secondary : tokens.foreground)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            if !chip { Spacer(minLength: 8) }

            Image(systemName: searchEnabled ? "magnifyingglass" : "chevron.up.chevron.down")
                .foregroundStyle(tokens.secondary)
                .accessibilityHidden(true)
        }

        if chip {
            row.modifier(FirstlightPickerChipChrome(error: error.isEmpty ? nil : tokens.error))
        } else {
            row
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(error.isEmpty ? tokens.outline : tokens.error, lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
    }

    private var searchableSheet: some View {
        NavigationStack {
            List {
                ForEach(
                    SelectPresentation.filteredIndices(labels: labels, query: searchQuery),
                    id: \.self
                ) { index in
                    Button {
                        select(index)
                        searchPresented = false
                    } label: {
                        HStack(spacing: 12) {
                            Text(labels[index])
                                .foregroundStyle(tokens.foreground)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            if isSelected(index) {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(tokens.accent)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: 44)
                    }
                    .disabled(!isOptionEnabled(index))
                    .accessibilityLabel(labels[index])
                    .accessibilityValue(isSelected(index) ? "Selected" : "Not selected")
                    .accessibilityAddTraits(isSelected(index) ? .isSelected : [])
                }
            }
            .navigationTitle(label.isEmpty ? accessibilityLabel : label)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchQuery,
                prompt: placeholder.isEmpty ? "Search options" : placeholder
            )
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(doneLabel) { searchPresented = false }
                }
            }
        }
    }

    private var selectedLabel: String? {
        guard let selectedValue = selectedValues.first,
              let index = values.firstIndex(of: selectedValue),
              labels.indices.contains(index)
        else {
            return nil
        }

        return labels[index]
    }

    private func isSelected(_ index: Int) -> Bool {
        guard let value = values.indices.contains(index) ? values[index] : nil else {
            return false
        }

        return selectedValues.contains(value)
    }

    private func isOptionEnabled(_ index: Int) -> Bool {
        !disabled && optionEnabled.indices.contains(index) && optionEnabled[index]
    }

    private func select(_ index: Int) {
        guard !awaitingPublication else { return }
        onSelection(index)
    }

    private var groupAccessibilityLabel: String {
        let base = accessibilityLabel.isEmpty ? label : accessibilityLabel
        return required && !base.isEmpty ? "\(base), required" : base
    }
}
