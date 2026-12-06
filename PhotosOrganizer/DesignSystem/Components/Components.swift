import SwiftUI

/// The one accent-filled control. Use it for the single action the user should see first.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DS.Typeface.label)
            .foregroundStyle(isEnabled ? .onAccent : .muted)
            .padding(.horizontal, DS.Space.l)
            .padding(.vertical, DS.Space.s)
            .background(isEnabled ? .accent : .paper2, in: .rect(cornerRadius: DS.Radius.m))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Everything else: ink text inside a hairline border.
struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DS.Typeface.label)
            .foregroundStyle(.ink)
            .padding(.horizontal, DS.Space.l)
            .padding(.vertical, DS.Space.s)
            .background(configuration.isPressed ? .paper2 : .paper, in: .rect(cornerRadius: DS.Radius.m))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.m).strokeBorder(.hairline, lineWidth: DS.Stroke.hairline))
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { .init() }
}

extension ButtonStyle where Self == QuietButtonStyle {
    static var quiet: QuietButtonStyle { .init() }
}

/// A small uppercase mono label that names a section.
struct Eyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(DS.Typeface.eyebrow)
            .tracking(1.6)
            .foregroundStyle(.muted)
    }
}

extension View {
    /// Paper surface, 1px hairline border, no shadow.
    func hairlineCard(padding: CGFloat = DS.Space.l) -> some View {
        self.padding(padding)
            .background(.paper, in: .rect(cornerRadius: DS.Radius.l))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.l).strokeBorder(.hairline, lineWidth: DS.Stroke.hairline))
    }
}
