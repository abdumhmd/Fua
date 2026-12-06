import SwiftUI

struct AcknowledgementsView: View {
    private struct Credit: Identifiable {
        let id: String
        let author: String
        let license: String
        let url: String
        let note: String
        var licenseFile: String? = nil
    }

    private let credits = [
        Credit(id: "Hairline", author: "Lucas Marques", license: "MIT",
               url: "https://github.com/lucasmarkes/hairline",
               note: "The isometric line figures and their tonal stroke roles are reinterpreted from Hairline's rules."),
        Credit(id: "diagram-design", author: "Cathryn Lavery", license: "MIT",
               url: "https://github.com/cathrynlavery/diagram-design",
               note: "The editorial palette roles, type roles, hairline borders and 4pt grid follow its design system."),
        Credit(id: "Instrument Serif", author: "The Instrument Serif Project Authors", license: "SIL OFL 1.1",
               url: "https://github.com/Instrument/instrument-serif",
               note: "Titles and callouts.", licenseFile: "OFL-InstrumentSerif"),
        Credit(id: "Geist and Geist Mono", author: "The Geist Project Authors", license: "SIL OFL 1.1",
               url: "https://github.com/vercel/geist-font",
               note: "Labels and technical values.", licenseFile: "OFL-Geist"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.xl) {
                Text("Acknowledgements").font(DS.Typeface.display).foregroundStyle(.ink)
                ForEach(credits) { credit in
                    VStack(alignment: .leading, spacing: DS.Space.xs) {
                        Text(credit.id).font(DS.Typeface.title).foregroundStyle(.ink)
                        Text("\(credit.author) · \(credit.license)").font(DS.Typeface.technical).foregroundStyle(.muted)
                        Text(credit.note).font(DS.Typeface.body).foregroundStyle(.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Link(credit.url, destination: URL(string: credit.url)!).font(DS.Typeface.technical).tint(.ink)
                        if let file = credit.licenseFile,
                           let url = Bundle.main.url(forResource: file, withExtension: "txt"),
                           let text = try? String(contentsOf: url, encoding: .utf8) {
                            DisclosureGroup("License") {
                                Text(text).font(DS.Typeface.technical).foregroundStyle(.muted).textSelection(.enabled)
                            }
                            .font(DS.Typeface.label).foregroundStyle(.ink)
                        }
                    }
                }
            }
            .padding(DS.Space.xxl)
        }
        .frame(width: 560, height: 560)
        .background(.paper)
    }
}
