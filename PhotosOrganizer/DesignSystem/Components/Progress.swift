import SwiftUI

/// A hairline track with a muted fill.
/// The fill is a scale, not a measured width: a GeometryReader here fed a layout loop in the split view.
struct Bar: View {
    let fraction: Double

    var body: some View {
        Rectangle().fill(.hairline)
            .overlay {
                Rectangle().fill(.muted).scaleEffect(x: min(max(fraction, 0), 1), anchor: .leading)
            }
            .frame(minWidth: DS.Space.xxxl)
            .frame(height: DS.Space.xs)
    }
}

/// A bar with "done of total" under it, in mono.
struct ProgressLine: View {
    let done: Int
    let total: Int
    var noun = ""

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            Bar(fraction: Double(done) / Double(max(total, 1))).frame(maxWidth: 360)
            Text("\(done.formatted()) of \(total.formatted())\(noun.isEmpty ? "" : " \(noun)")")
                .font(DS.Typeface.technical).foregroundStyle(.muted)
        }
        .accessibilityElement(children: .combine)
    }
}
