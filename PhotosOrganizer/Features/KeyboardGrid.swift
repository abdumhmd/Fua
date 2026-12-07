import SwiftUI

/// Arrow keys move a focus ring through rows of photos; Space stages or unstages the focused one,
/// Return previews it.
/// Left and right follow reading order; up and down keep the column, clamped to the shorter row.
struct KeyboardGrid: ViewModifier {
    let rows: [[String]]
    @Binding var focused: String?
    let toggle: (String) -> Void
    var preview: (String) -> Void = { _ in }
    @FocusState private var hasFocus: Bool

    func body(content: Content) -> some View {
        content
            .focusable()
            .focused($hasFocus)
            .focusEffectDisabled()
            .onAppear { hasFocus = true }
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow, .space, .return]) { press in
                if press.key == .return, let focused {
                    preview(focused)
                } else if press.key == .space, let focused {
                    toggle(focused)
                } else {
                    focused = KeyboardGrid.move(from: focused, key: press.key, in: rows)
                }
                return rows.isEmpty ? .ignored : .handled
            }
    }

    nonisolated static func move(from id: String?, key: KeyEquivalent, in rows: [[String]]) -> String? {
        let flat = rows.flatMap { $0 }
        guard let id, let r = rows.firstIndex(where: { $0.contains(id) }), let c = rows[r].firstIndex(of: id)
        else { return flat.first }
        switch key {
        case .leftArrow: return flat[max(flat.firstIndex(of: id)! - 1, 0)]
        case .rightArrow: return flat[min(flat.firstIndex(of: id)! + 1, flat.count - 1)]
        case .upArrow: return r > 0 ? rows[r - 1][min(c, rows[r - 1].count - 1)] : id
        case .downArrow: return r < rows.count - 1 ? rows[r + 1][min(c, rows[r + 1].count - 1)] : id
        default: return id
        }
    }

    /// How many tiles an adaptive grid of `minimum`-wide items fits in `width`.
    nonisolated static func columns(width: CGFloat, minimum: CGFloat = 136, spacing: CGFloat = 12) -> Int { // DS.Space.m, which is main-actor isolated
        max(1, Int((width + spacing) / (minimum + spacing)))
    }

    nonisolated static func rows(_ ids: [String], columns: Int) -> [[String]] {
        stride(from: 0, to: ids.count, by: columns).map { Array(ids[$0..<min($0 + columns, ids.count)]) }
    }
}
