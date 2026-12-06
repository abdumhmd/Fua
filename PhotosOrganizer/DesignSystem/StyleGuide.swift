import SwiftUI

/// Every token and component on one page, for reviewing the look before screens are built.
struct StyleGuide: View {
    var body: some View {
        ScrollView { sheet }.background(.paper)
    }

    var sheet: some View {
            VStack(alignment: .leading, spacing: DS.Space.xxl) {
                VStack(alignment: .leading, spacing: DS.Space.s) {
                    Eyebrow("Design system")
                    Text("Style guide").font(DS.Typeface.display).foregroundStyle(.ink)
                    Text("Editorial and restrained: one accent, hairlines, no shadows.")
                        .font(DS.Typeface.callout).foregroundStyle(.muted)
                }

                section("Palette") {
                    ForEach(DS.tones) { tone in
                        HStack(spacing: DS.Space.m) {
                            RoundedRectangle(cornerRadius: DS.Radius.s).fill(tone.color)
                                .frame(width: 32, height: 32)
                                .overlay(RoundedRectangle(cornerRadius: DS.Radius.s).strokeBorder(.hairline))
                            Text(tone.id).font(DS.Typeface.label).foregroundStyle(.ink).frame(width: 96, alignment: .leading)
                            Text(String(format: "#%06X  /  #%06X", tone.light, tone.dark))
                                .font(DS.Typeface.technical).foregroundStyle(.muted)
                            if DS.textTones.contains(where: { $0.id == tone.id }) {
                                Text(String(format: "%.1f : 1  /  %.1f : 1",
                                            DS.contrast(tone.light, DS.paper.light), DS.contrast(tone.dark, DS.paper.dark)))
                                    .font(DS.Typeface.technical).foregroundStyle(.muted)
                            }
                        }
                    }
                }

                section("Type") {
                    Text("Display — Where your space goes").font(DS.Typeface.display).foregroundStyle(.ink)
                    Text("Title — Similar shots").font(DS.Typeface.title).foregroundStyle(.ink)
                    Text("Callout — Sharpest of the six, eyes open.").font(DS.Typeface.callout).foregroundStyle(.ink)
                    Text("Label — Screenshots").font(DS.Typeface.label).foregroundStyle(.ink)
                    Text("Body — Nothing changes until you approve a batch.").font(DS.Typeface.body).foregroundStyle(.ink)
                    Eyebrow("Eyebrow — Cluster 12 of 340")
                    Text("Technical — 4032×3024 · 3.2 MB · 2025-07-14 18:02 · d 0.41")
                        .font(DS.Typeface.technical).foregroundStyle(.muted)
                }

                section("Spacing · 4pt grid") {
                    ForEach(DS.Space.all, id: \.self) { value in
                        HStack(spacing: DS.Space.m) {
                            Rectangle().fill(.ink).frame(width: value, height: DS.Space.s)
                            Text("\(Int(value))").font(DS.Typeface.technical).foregroundStyle(.muted)
                        }
                    }
                }

                section("Radius and stroke") {
                    HStack(spacing: DS.Space.l) {
                        ForEach(DS.Radius.all, id: \.self) { r in
                            VStack(spacing: DS.Space.xs) {
                                RoundedRectangle(cornerRadius: r).strokeBorder(.ink, lineWidth: DS.Stroke.hairline)
                                    .frame(width: 48, height: 48)
                                Text("r \(Int(r))").font(DS.Typeface.technical).foregroundStyle(.muted)
                            }
                        }
                        VStack(spacing: DS.Space.xs) {
                            Rectangle().fill(.hairline).frame(width: 48, height: DS.Stroke.hairline).frame(height: 48)
                            Text("hairline 1").font(DS.Typeface.technical).foregroundStyle(.muted)
                        }
                    }
                }

                section("Figure tones") {
                    HStack(spacing: DS.Space.l) {
                        ForEach([("plate", DS.Figure.plate), ("hi", DS.Figure.hi), ("edge", DS.Figure.edge),
                                 ("mid", DS.Figure.mid), ("lo", DS.Figure.lo)], id: \.0) { name, color in
                            VStack(spacing: DS.Space.xs) {
                                RoundedRectangle(cornerRadius: DS.Radius.s).strokeBorder(color, lineWidth: 2)
                                    .background(DS.Figure.plate, in: .rect(cornerRadius: DS.Radius.s))
                                    .frame(width: 48, height: 32)
                                Text(name).font(DS.Typeface.technical).foregroundStyle(.muted)
                            }
                        }
                    }
                    Text("Figure stroke \(String(format: "%.1f", DS.Stroke.figure))pt")
                        .font(DS.Typeface.technical).foregroundStyle(.muted)
                }

                section("Components") {
                    HStack(spacing: DS.Space.m) {
                        Button("Apply 214 changes") {}.buttonStyle(.primary)
                        Button("Apply") {}.buttonStyle(.primary).disabled(true)
                        Button("Review") {}.buttonStyle(.quiet)
                    }
                    VStack(alignment: .leading, spacing: DS.Space.xs) {
                        Eyebrow("Screenshots")
                        Text("1,204").font(DS.Typeface.title).foregroundStyle(.ink)
                        Text("3.1 GB").font(DS.Typeface.technical).foregroundStyle(.muted)
                    }
                    .frame(width: 192, alignment: .leading)
                    .hairlineCard()
                }

                section("Figure · hover to fan") {
                    PhotoStack().frame(width: 320)
                }
            }
            .padding(DS.Space.xxl)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.m) {
            Eyebrow(title)
            Rectangle().fill(.hairline).frame(height: DS.Stroke.hairline)
            content()
        }
    }
}

#Preview("Light") { StyleGuide().frame(width: 720, height: 960).preferredColorScheme(.light) }
#Preview("Dark") { StyleGuide().frame(width: 720, height: 960).preferredColorScheme(.dark) }
