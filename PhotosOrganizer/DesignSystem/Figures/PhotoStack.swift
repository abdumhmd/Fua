import SwiftUI

/// A stack of photo frames, drawn in thin isometric lines, that fans toward the pointer.
/// Follows Hairline's rules: opaque plates painted back to front, one bright edge (the top frame),
/// a composed rest pose, a spring for the pointer, and a hit test that never reads moving geometry.
struct PhotoStack: View {
    var frames = 5
    @State private var fan = 0.0
    @State private var width: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PhotoStackDrawing(fan: fan, frames: frames)
            .aspectRatio(5 / 4, contentMode: .fit)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                // The pointer's x across the view, not the drawn geometry, so the answer cannot flicker.
                var target = 0.0
                if case .active(let p) = phase { target = min(max(p.x / width * 2 - 1, -1), 1) }
                withAnimation(reduceMotion ? nil : DS.Motion.follow) { fan = target }
            }
            .accessibilityElement()
            .accessibilityLabel("A stack of photos")
    }
}

struct PhotoStackDrawing: View, Animatable {
    var fan: Double
    let frames: Int
    /// 1 draws the figure's 0.9pt line; the app icon thickens it so small sizes still read.
    var lineScale: CGFloat = 1
    var animatableData: Double {
        get { fan }
        set { fan = newValue }
    }

    /// Rest lean per frame, in degrees: uneven on purpose, so rest is a composition and not a pile.
    private static let rest: [Double] = [-9, -3, 3, -2, 5]

    var body: some View {
        Canvas { ctx, size in
            let line = Iso.fit(&ctx, size) * lineScale
            for i in 0..<frames {
                let t = Double(i) / Double(max(frames - 1, 1)) // 0 at the bottom, 1 at the top
                let isTop = i == frames - 1
                let frame = Iso.Frame(angle: Self.rest[i % Self.rest.count] + fan * 16 * t,
                                      dx: fan * 18 * t,
                                      z: Double(i) * (9 + 6 * abs(fan)))
                Iso.plate(ctx, frame, Iso.roundedRect(w: 150, h: 112, r: 6),
                          edge: isTop ? DS.Figure.hi : DS.Figure.edge, line: line)
                ctx.stroke(frame.path(Iso.roundedRect(w: 128, h: 90, r: 3)),
                           with: .color(isTop ? DS.Figure.mid : DS.Figure.lo), lineWidth: line)
                if isTop { Iso.picture(ctx, frame, line: line) }
            }
        }
    }
}

#Preview {
    PhotoStack().frame(width: 400).padding(DS.Space.xl).background(.paper)
}
