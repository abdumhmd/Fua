import SwiftUI

/// A hairline track with a muted fill.
struct Bar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(.hairline)
                Rectangle().fill(.muted).frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: DS.Space.xs)
        .frame(minWidth: 120)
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
