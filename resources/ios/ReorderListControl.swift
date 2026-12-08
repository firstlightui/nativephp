import SwiftUI
import UIKit

/// A grouped `UITableView` held in editing mode, one table section per list section, so rows
/// show the system reorder handles and drop into any slot: the end of a section, the start of
/// the next, or an empty one. SwiftUI's `List` can't move rows between sections, and drawing
/// the headers as unmovable rows refused every drop at a header's own index. Every move is also
/// an accessibility action, so dragging is never the only way.
struct FirstlightReorderListField: View {
    let configuration: ReorderListRendererConfiguration
    let sections: [[Int]]
    let theme: NativeUITokens
    /// Row, destination section, position among that section's other rows. Returns whether
    /// the move was proposed.
    let onMove: (Int, Int, Int) -> Bool
    /// True while PHP has not answered the last proposal.
    var awaitingPublication = false

    /// The row whose place is announced once PHP has published, so a move PHP corrects or
    /// refuses is announced where the row really ends up.
    /// Rows are slots in the published order, so the moved row is remembered by its value.
    @State private var announcing: String?
    /// The table's laid-out content height. Measuring it inside SwiftUI's layout pass would lay
    /// out the hosted rows during that pass, which SwiftUI aborts on, so the table reports it after.
    @State private var tableHeight: CGFloat = 0

    private var showsHeaders: Bool { !configuration.sectionKeys.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !configuration.label.isEmpty {
                Text(configuration.label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.onSurface)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ReorderListTable(
                configuration: configuration,
                sections: sections,
                theme: theme,
                header: { header($0) },
                row: { rowView($0) },
                onMove: { row, section, position in move(row, to: section, position: position) },
                onHeight: { tableHeight = $0 }
            )
            .frame(height: tableHeight > 0 ? tableHeight : CGFloat(configuration.rowValues.count + sections.count) * 52)
            .onChange(of: AnnouncementTrigger(row: announcing, awaiting: awaitingPublication, sections: sections)) { _, trigger in
                guard let value = trigger.row, !trigger.awaiting else { return }
                announcing = nil
                if let row = configuration.rowValues.firstIndex(of: value) { announce(row) }
            }
            .disabled(configuration.disabled)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(configuration.accessibilityLabel)
            .accessibilityHint(configuration.accessibilityHint)

            if !configuration.error.isEmpty {
                Text(configuration.error)
                    .font(.footnote)
                    .foregroundStyle(theme.destructive)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !configuration.helper.isEmpty {
                Text(configuration.helper)
                    .font(.footnote)
                    .foregroundStyle(theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func header(_ section: Int) -> some View {
        Text(configuration.sectionLabels.indices.contains(section) ? configuration.sectionLabels[section] : "")
            .font(.footnote)
            .textCase(.uppercase)
            .foregroundStyle(theme.onSurfaceVariant)
            .accessibilityAddTraits(.isHeader)
    }

    private func rowView(_ row: Int) -> some View {
        let locked = configuration.rowLocked.indices.contains(row) && configuration.rowLocked[row]
        let icon = configuration.rowIcons.indices.contains(row) ? configuration.rowIcons[row] : ""
        let supporting = configuration.rowSupporting.indices.contains(row) ? configuration.rowSupporting[row] : ""
        let place = location(of: row)

        return HStack(spacing: 12) {
            if !icon.isEmpty {
                NativeIconView(icon, pointSize: 20, relativeTo: .body)
                    .foregroundStyle(theme.onSurfaceVariant)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(configuration.rowLabels[row])
                    .foregroundStyle(theme.onSurface)
                if !supporting.isEmpty {
                    Text(supporting)
                        .font(.footnote)
                        .foregroundStyle(theme.onSurfaceVariant)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if locked {
                Image(systemName: "lock.fill")
                    .foregroundStyle(theme.onSurfaceVariant)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(spokenValue(row: row, locked: locked, place: place))
        .accessibilityActions {
            if !locked, let place {
                // Edit mode already gives each row the system's Move up and Move down, which skip
                // locked rows and stop at section ends, so only moves between sections are added.
                ForEach(Array(sections.indices), id: \.self) { section in
                    if section != place.section, configuration.moveToLabels.indices.contains(section) {
                        Button(configuration.moveToLabels[section]) {
                            move(row, to: section, position: sections[section].count)
                        }
                    }
                }
            }
        }
    }

    private func location(of row: Int) -> (section: Int, position: Int)? {
        for (section, rows) in sections.enumerated() {
            if let position = rows.firstIndex(of: row) { return (section, position) }
        }
        return nil
    }

    private func spokenValue(row: Int, locked: Bool, place: (section: Int, position: Int)?) -> String {
        var parts: [String] = []
        if let place {
            if showsHeaders, configuration.sectionLabels.indices.contains(place.section) {
                parts.append(configuration.sectionLabels[place.section])
            }
            parts.append(configuration.spokenPosition(place.position + 1, of: sections[place.section].count))
        }
        if locked { parts.append(configuration.lockedLabel) }
        return parts.joined(separator: ", ")
    }

    @discardableResult
    private func move(_ row: Int, to section: Int, position: Int) -> Bool {
        let value = configuration.rowValues.indices.contains(row) ? configuration.rowValues[row] : nil
        guard onMove(row, section, position) else { return false }
        announcing = value
        return true
    }

    private func announce(_ row: Int) {
        guard let place = location(of: row) else { return }
        var announcement = configuration.rowLabels[row]
        if showsHeaders, configuration.sectionLabels.indices.contains(place.section) {
            announcement += ", " + configuration.sectionLabels[place.section]
        }
        announcement += ", " + configuration.spokenPosition(place.position + 1, of: sections[place.section].count)
        AccessibilityNotification.Announcement(announcement).post()
    }
}

private struct AnnouncementTrigger: Equatable {
    let row: String?
    let awaiting: Bool
    let sections: [[Int]]
}

/// The table behind the field. It draws rows by value, so when PHP publishes a new order the
/// rows keep their content, and a drop that PHP accepts unchanged redraws nothing.
struct ReorderListTable: UIViewRepresentable {
    let configuration: ReorderListRendererConfiguration
    let sections: [[Int]]
    let theme: NativeUITokens
    let header: (Int) -> AnyView
    let row: (Int) -> AnyView
    let onMove: (Int, Int, Int) -> Bool
    var onHeight: (CGFloat) -> Void = { _ in }

    init<Header: View, Row: View>(
        configuration: ReorderListRendererConfiguration,
        sections: [[Int]],
        theme: NativeUITokens,
        @ViewBuilder header: @escaping (Int) -> Header,
        @ViewBuilder row: @escaping (Int) -> Row,
        onMove: @escaping (Int, Int, Int) -> Bool,
        onHeight: @escaping (CGFloat) -> Void = { _ in }
    ) {
        self.configuration = configuration
        self.sections = sections
        self.theme = theme
        self.header = { AnyView(header($0)) }
        self.row = { AnyView(row($0)) }
        self.onMove = onMove
        self.onHeight = onHeight
    }

    /// Row values per section, as drawn.
    var values: [[String]] {
        sections.map { rows in rows.compactMap { configuration.rowValues.indices.contains($0) ? configuration.rowValues[$0] : nil } }
    }

    func makeCoordinator() -> ReorderListTableCoordinator { ReorderListTableCoordinator() }

    func makeUIView(context: Context) -> UITableView {
        let table = UITableView(frame: .zero, style: .insetGrouped)
        table.backgroundColor = .clear
        table.isScrollEnabled = false
        table.allowsSelection = false
        table.layoutMargins = .zero
        table.preservesSuperviewLayoutMargins = false
        table.insetsLayoutMarginsFromSafeArea = false
        table.cellLayoutMarginsFollowReadableWidth = false
        table.contentInsetAdjustmentBehavior = .never
        table.sectionHeaderTopPadding = 0
        table.tableHeaderView = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: CGFloat.leastNonzeroMagnitude))
        table.tableFooterView = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: CGFloat.leastNonzeroMagnitude))
        table.estimatedRowHeight = 52
        context.coordinator.attach(table)
        context.coordinator.update(self)
        return table
    }

    func updateUIView(_ table: UITableView, context: Context) {
        context.coordinator.update(self)
    }
}

@MainActor
final class ReorderListTableCoordinator: NSObject, UITableViewDataSource, UITableViewDelegate {
    static let cellID = "firstlight-reorder-list-row"
    static let headerID = "firstlight-reorder-list-header"

    weak var table: UITableView?
    private var source: ReorderListTable?
    /// Row values per section as the table draws them: the source's, or a drop not yet answered.
    private(set) var shown: [[String]] = []
    private var shownConfiguration: ReorderListRendererConfiguration?
    private var shownTheme: NativeUITokens?

    func attach(_ table: UITableView) {
        table.register(UITableViewCell.self, forCellReuseIdentifier: Self.cellID)
        table.register(UITableViewHeaderFooterView.self, forHeaderFooterViewReuseIdentifier: Self.headerID)
        table.dataSource = self
        table.delegate = self
        self.table = table
        heightObservation = table.observe(\.contentSize, options: [.new]) { [weak self] table, _ in
            let height = table.contentSize.height
            // After the layout pass that changed it, never during one.
            Task { @MainActor in self?.report(height) }
        }
    }

    private var heightObservation: NSKeyValueObservation?
    private var reportedHeight: CGFloat = 0

    private func report(_ height: CGFloat) {
        guard height > 0, abs(height - reportedHeight) > 0.5 else { return }
        reportedHeight = height
        source?.onHeight(height)
    }

    /// True while the table animates a drop. Changing its rows then draws them over each other,
    /// so PHP's answer waits until the drop has settled.
    private var settling = false

    func update(_ source: ReorderListTable) {
        self.source = source
        table?.isEditing = !source.configuration.disabled
        if !settling { apply(source) }
    }

    /// Draw the source's order. Rows PHP moved, such as a tab a full bar pushes into More, slide
    /// to their new places; the reload after them only redraws content and card corners.
    private func apply(_ source: ReorderListTable) {
        let values = source.values
        guard values != shown || source.configuration != shownConfiguration || source.theme != shownTheme else { return }
        let old = shown
        shown = values
        shownConfiguration = source.configuration
        shownTheme = source.theme
        guard let table else { return }

        let place = Dictionary(uniqueKeysWithValues: values.enumerated().flatMap { section, rows in
            rows.enumerated().map { ($1, IndexPath(row: $0, section: section)) }
        })
        let moves = old.enumerated().flatMap { section, rows in
            rows.enumerated().compactMap { row, value -> (IndexPath, IndexPath)? in
                guard let to = place[value] else { return nil }
                let from = IndexPath(row: row, section: section)
                return from == to ? nil : (from, to)
            }
        }
        let sameRows = old.count == values.count && Set(old.joined()) == Set(values.joined())
            && old.joined().count == values.joined().count
        guard sameRows, !moves.isEmpty, table.window != nil else {
            UIView.performWithoutAnimation { table.reloadData() }
            return
        }
        table.performBatchUpdates {
            for (from, to) in moves { table.moveRow(at: from, to: to) }
        } completion: { _ in
            UIView.performWithoutAnimation { table.reloadData() }
        }
    }

    private func rowIndex(at indexPath: IndexPath) -> Int? {
        guard let source, shown.indices.contains(indexPath.section),
              shown[indexPath.section].indices.contains(indexPath.row) else { return nil }
        return source.configuration.rowValues.firstIndex(of: shown[indexPath.section][indexPath.row])
    }

    private func locked(_ row: Int?) -> Bool {
        guard let row, let source else { return true }
        return source.configuration.rowLocked.indices.contains(row) && source.configuration.rowLocked[row]
    }

    func numberOfSections(in tableView: UITableView) -> Int { shown.count }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        shown.indices.contains(section) ? shown[section].count : 0
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.cellID, for: indexPath)
        if let source, let row = rowIndex(at: indexPath) {
            cell.contentConfiguration = UIHostingConfiguration { source.row(row) }.minSize(height: 44)
            // The system names the reorder control after the cell.
            cell.accessibilityLabel = source.configuration.rowLabels.indices.contains(row) ? source.configuration.rowLabels[row] : nil
            let last = indexPath.row == shown[indexPath.section].count - 1
            var background = UIBackgroundConfiguration.clear()
            background.customView = ReorderListCardSlice(
                color: UIColor(source.theme.surface), first: indexPath.row == 0, last: last
            )
            cell.backgroundConfiguration = background
            cell.separatorInset.right = last ? tableView.bounds.width : 0
        }
        return cell
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard let source, !source.configuration.sectionKeys.isEmpty else { return nil }
        let view = tableView.dequeueReusableHeaderFooterView(withIdentifier: Self.headerID)
        view?.contentConfiguration = UIHostingConfiguration { source.header(section) }
            .margins(.horizontal, 20)
            .margins(.top, section == 0 ? 0 : 16)
            .margins(.bottom, 6)
        view?.backgroundConfiguration = .clear()
        return view
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        source?.configuration.sectionKeys.isEmpty == false ? UITableView.automaticDimension : (section == 0 ? 0 : 16)
    }

    func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        CGFloat.leastNonzeroMagnitude
    }

    func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? { nil }

    func tableView(_ tableView: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle { .none }

    func tableView(_ tableView: UITableView, shouldIndentWhileEditingRowAt indexPath: IndexPath) -> Bool { false }

    func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        source?.configuration.disabled == false && !locked(rowIndex(at: indexPath))
    }

    /// The table has already moved the row, so its drawn order is the draft. `to.row` counts the
    /// destination section's rows without the moved one, which is the position PHP's slots use.
    func tableView(_ tableView: UITableView, moveRowAt from: IndexPath, to: IndexPath) {
        guard from != to, let source, let row = rowIndex(at: from) else { return }
        let value = shown[from.section].remove(at: from.row)
        shown[to.section].insert(value, at: min(to.row, shown[to.section].count))
        settling = true
        _ = source.onMove(row, to.section, to.row)
        // The drop animation takes about a quarter of a second. Then draw what PHP has published
        // by now, or the draft, with the new first and last rows of each card rounded; a refused
        // move slides back. A later answer from PHP is drawn as it arrives.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self else { return }
            self.settling = false
            self.shownConfiguration = nil
            if let source = self.source { self.apply(source) }
        }
    }
}

/// Headers are drawn above a zero-margin table, where the system draws square sections, so
/// each cell draws its own slice of the card, rounding the outer corners of its section.
final class ReorderListCardSlice: UIView {
    init(color: UIColor, first: Bool, last: Bool) {
        super.init(frame: .zero)
        backgroundColor = color
        layer.cornerCurve = .continuous
        layer.cornerRadius = if #available(iOS 26, *) { 26 } else { 10 }
        var corners: CACornerMask = []
        if first { corners.formUnion([.layerMinXMinYCorner, .layerMaxXMinYCorner]) }
        if last { corners.formUnion([.layerMinXMaxYCorner, .layerMaxXMaxYCorner]) }
        layer.maskedCorners = corners
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
