import SwiftUI

/// Every visual token lives here. Screens never use a raw colour, size or font.
enum DS {

    // MARK: Palette — paper, ink, muted, hairline, one accent

    struct Tone: Identifiable, Sendable {
        let id: String
        let light: UInt32
        let dark: UInt32
        let color: Color

        nonisolated init(_ id: String, _ light: UInt32, _ dark: UInt32) {
            self.id = id; self.light = light; self.dark = dark
            color = Color(light: light, dark: dark)
        }
    }

    nonisolated static let paper    = Tone("paper",    0xF6F3EE, 0x1A1917)
    nonisolated static let paper2   = Tone("paper2",   0xEEEAE3, 0x24221F)
    nonisolated static let ink      = Tone("ink",      0x1E1D1B, 0xF2EFEA)
    nonisolated static let muted    = Tone("muted",    0x56606C, 0xA2AAB4)
    nonisolated static let hairline = Tone("hairline", 0xD3CFC8, 0x3B3936)
    nonisolated static let accent   = Tone("accent",   0xB0431B, 0xEE8A5A)
    nonisolated static let onAccent = Tone("onAccent", 0xFFFFFF, 0x1A1917)

    nonisolated static let tones = [paper, paper2, ink, muted, hairline, accent, onAccent]
    /// Tones used as text on paper; each must clear WCAG AA (4.5:1) in both modes.
    nonisolated static let textTones = [ink, muted, accent]

    // MARK: Spacing, radius, stroke — all on the 4pt grid except the figure stroke

    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 48
        static let all = [xs, s, m, l, xl, xxl, xxxl]
    }

    enum Radius {
        static let s: CGFloat = 4
        static let m: CGFloat = 6
        static let l: CGFloat = 8
        static let all = [s, m, l]
    }

    enum Stroke {
        static let hairline: CGFloat = 1
        static let figure: CGFloat = 0.9
    }

    // MARK: Type — serif for titles and callouts, sans for labels, mono for technical values
    // Type sizes follow a role ramp, not the 4pt grid (diagram-design's rule).

    enum Typeface {
        static let display   = Font.custom("InstrumentSerif-Regular", size: 28, relativeTo: .largeTitle)
        static let title     = Font.custom("InstrumentSerif-Regular", size: 20, relativeTo: .title)
        static let callout   = Font.custom("InstrumentSerif-Italic", size: 15, relativeTo: .body)
        static let label     = Font.custom("Geist-Medium", size: 13, relativeTo: .body)
        static let body      = Font.custom("Geist-Regular", size: 13, relativeTo: .body)
        static let eyebrow   = Font.custom("GeistMono-Medium", size: 10, relativeTo: .caption)
        static let technical = Font.custom("GeistMono-Regular", size: 11, relativeTo: .caption)
    }

    // MARK: Figures — Hairline's tonal stroke roles

    enum Figure {
        static let plate = DS.paper.color      // fill behind a figure; matches the background
        static let hi = DS.accent.color        // the one lit element
        static let edge = DS.ink.color.opacity(0.7) // silhouettes
        static let mid = DS.muted.color        // every other stroke
        static let lo = DS.hairline.color      // what recedes
    }

    // MARK: Motion — Hairline's two clocks

    enum Motion {
        /// A discrete choice (which item): long ease-out.
        static let choose = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.7)
        /// A continuous input (where the pointer is): spring k 100 · c 18 · m 1.
        static let follow = Animation.interpolatingSpring(mass: 1, stiffness: 100, damping: 18)
    }

    /// WCAG 2.x contrast ratio between two sRGB hex colours.
    nonisolated static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func luminance(_ hex: UInt32) -> Double {
            let c: [Double] = [hex >> 16, hex >> 8, hex].map { channel in
                let v = Double(channel & 0xFF) / 255
                return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
        }
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}

extension Color {
    /// A colour that follows the system appearance.
    nonisolated init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255,
                           green: CGFloat(hex >> 8 & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

extension ShapeStyle where Self == Color {
    static var paper: Color { DS.paper.color }
    static var paper2: Color { DS.paper2.color }
    static var ink: Color { DS.ink.color }
    static var muted: Color { DS.muted.color }
    static var hairline: Color { DS.hairline.color }
    static var accent: Color { DS.accent.color }
    static var onAccent: Color { DS.onAccent.color }
}
