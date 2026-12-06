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

private struct PhotoStackDrawing: View, Animatable {
    var fan: Double
    let frames: Int
    var animatableData: Double {
        get { fan }
        set { fan = newValue }
    }

    /// Rest lean per frame, in degrees: uneven on purpose, so rest is a composition and not a pile.
    private static let rest: [Double] = [-9, -3, 3, -2, 5]

    var body: some View {
        Canvas { ctx, size in
            let scale = size.width / Iso.viewBox.width
            ctx.scaleBy(x: scale, y: scale)
            let line = DS.Stroke.figure / scale // 0.9pt on screen at any size

            for i in 0..<frames {
                let t = Double(i) / Double(max(frames - 1, 1)) // 0 at the bottom, 1 at the top
                let isTop = i == frames - 1
                let frame = Iso.Frame(angle: Self.rest[i % Self.rest.count] + fan * 16 * t,
                                      dx: fan * 18 * t,
                                      z: Double(i) * (9 + 6 * abs(fan)))
                let outer = Iso.roundedRect(w: 150, h: 112, r: 6)

                // Thickness: a second outline just under the face, filled so it hides what is behind.
                let under = frame.path(outer, dz: -2.5)
                ctx.fill(under, with: .color(DS.Figure.plate))
                ctx.stroke(under, with: .color(DS.Figure.lo), lineWidth: line)

                let face = frame.path(outer)
                ctx.fill(face, with: .color(DS.Figure.plate))
                ctx.stroke(face, with: .color(isTop ? DS.Figure.hi : DS.Figure.edge), lineWidth: line)
                ctx.stroke(frame.path(Iso.roundedRect(w: 128, h: 90, r: 3)),
                           with: .color(isTop ? DS.Figure.mid : DS.Figure.lo), lineWidth: line)

                if isTop { // the picture on the top print: hills on a horizon, and a sun
                    let hills = [(-64.0, 0.0), (-40, -12), (-24, -4), (0, -22), (28, 0), (64, -8)]
                    ctx.stroke(frame.path(hills.map { CGPoint(x: $0.0, y: $0.1 + 24) }, closed: false),
                               with: .color(DS.Figure.mid), lineWidth: line)
                    let sun = Iso.roundedRect(w: 16, h: 16, r: 8).map { CGPoint(x: $0.x + 36, y: $0.y - 24) }
                    ctx.stroke(frame.path(sun), with: .color(DS.Figure.mid), lineWidth: line)
                }
            }
        }
    }
}

/// Hairline's 2:1 isometric camera on a 400 × 320 view box.
private enum Iso {
    static let viewBox = CGSize(width: 400, height: 320)
    static let scale = 1.25
    static let center = CGPoint(x: 200, y: 200)

    struct Frame {
        let angle: Double // in-plane rotation, degrees
        let dx: Double    // slide along x, toward the pointer
        let z: Double     // height above the ground plane

        func path(_ local: [CGPoint], dz: Double = 0, closed: Bool = true) -> Path {
            let a = angle * .pi / 180
            let pts = local.map { p -> CGPoint in
                let x = p.x * cos(a) - p.y * sin(a) + dx
                let y = p.x * sin(a) + p.y * cos(a)
                return project(x, y, z + dz)
            }
            var path = Path()
            path.addLines(pts)
            if closed { path.closeSubpath() }
            return path
        }
    }

    static func project(_ x: Double, _ y: Double, _ z: Double) -> CGPoint {
        let k = cos(Double.pi / 4) * scale
        return CGPoint(x: center.x + (x - y) * k, y: center.y + (x + y) * k * 0.5 - z * scale)
    }

    /// A rounded rectangle centred on the origin, four steps per corner.
    static func roundedRect(w: Double, h: Double, r: Double) -> [CGPoint] {
        let corners = [(w / 2 - r, h / 2 - r), (-w / 2 + r, h / 2 - r), (-w / 2 + r, -h / 2 + r), (w / 2 - r, -h / 2 + r)]
        return corners.enumerated().flatMap { n, c in
            (0...4).map { k in
                let a = (Double(n) * 90 + Double(k) * 22.5) * .pi / 180
                return CGPoint(x: c.0 + r * cos(a), y: c.1 + r * sin(a))
            }
        }
    }
}

#Preview {
    PhotoStack().frame(width: 400).padding(DS.Space.xl).background(.paper)
}
