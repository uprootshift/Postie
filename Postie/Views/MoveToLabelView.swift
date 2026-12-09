import SwiftUI

/// The keyboard rules of the Move to popover, apart from the view so they can be tested.
nonisolated struct MoveToLabelKeys {
    enum Key: Equatable {
        case up, down, `return`, escape
        case character(String)
    }

    enum Outcome: Equatable {
        case handled
        case ignored
        case choose(MoveToLabelOptions.Row)
        case close
    }

    let rows: [MoveToLabelOptions.Row]
    private(set) var highlighted = 0

    init(rows: [MoveToLabelOptions.Row]) { self.rows = rows }

    mutating func handle(_ key: Key) -> Outcome {
        switch key {
        case .escape:
            return .close
        case .up, .down:
            guard !rows.isEmpty else { return .ignored }
            highlighted = (highlighted + (key == .down ? 1 : -1) + rows.count) % rows.count
            return .handled
        case .return:
            return rows.indices.contains(highlighted) ? .choose(rows[highlighted]) : .ignored
        case .character(let text):
            guard let row = rows.first(where: { $0.letter.caseInsensitiveCompare(text) == .orderedSame }) else { return .ignored }
            return .choose(row)
        }
    }
}

/// The "Move to" popover: one row per destination with its letter, driven by the keyboard or a click.
struct MoveToLabelView: View {
    let rows: [MoveToLabelOptions.Row]
    let choose: (MoveToLabelOptions.Row) -> Void
    let close: () -> Void

    @State private var keys: MoveToLabelKeys
    @FocusState private var isFocused: Bool

    init(rows: [MoveToLabelOptions.Row], choose: @escaping (MoveToLabelOptions.Row) -> Void, close: @escaping () -> Void) {
        self.rows = rows
        self.choose = choose
        self.close = close
        _keys = State(initialValue: MoveToLabelKeys(rows: rows))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Move to")
                .font(.headline)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 6)
            ForEach(Array(rows.enumerated()), id: \.element.title) { index, row in
                Button { choose(row) } label: {
                    HStack {
                        Text(row.title)
                        Spacer(minLength: 16)
                        Text(row.letter.uppercased()).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .background(index == keys.highlighted ? Color.accentColor.opacity(0.25) : .clear)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, 6)
        .frame(width: 220)
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onKeyPress(phases: .down) { press in
            let key: MoveToLabelKeys.Key
            switch press.key {
            case .upArrow: key = .up
            case .downArrow: key = .down
            case .return: key = .return
            case .escape: key = .escape
            default:
                guard press.modifiers.isDisjoint(with: [.command, .control, .option]) else { return .ignored }
                key = .character(press.characters)
            }
            switch keys.handle(key) {
            case .handled: return .handled
            case .ignored: return .ignored
            case .choose(let row): choose(row); return .handled
            case .close: close(); return .handled
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Move to")
    }
}
