import SwiftUI

/// A still isometric figure for each kind of asset on the dashboard.
/// `lit` gives the silhouette the one bright stroke; only one figure on a screen should have it.
struct KindFigure: View {
    let kind: AssetKind
    var lit = false

    var body: some View {
        Canvas { ctx, size in
            let line = Iso.fit(&ctx, size)
            let edge = lit ? DS.Figure.hi : DS.Figure.edge
            let lift = 32.0 // a single plate sits low in the frame; raise it to the centre
            let print = Iso.Frame(angle: -6, z: lift)

            switch kind {
            case .photo:
                Iso.plate(ctx, print, Iso.roundedRect(w: 150, h: 112, r: 6), edge: edge, line: line)
                inner(ctx, print, w: 128, h: 90, line: line)
                Iso.picture(ctx, print, line: line)

            case .livePhoto:
                Iso.plate(ctx, print, Iso.roundedRect(w: 150, h: 112, r: 6), edge: edge, line: line)
                inner(ctx, print, w: 128, h: 90, line: line)
                for (r, tone) in [(8.0, DS.Figure.mid), (18, DS.Figure.mid), (30, DS.Figure.lo)] {
                    ctx.stroke(print.path(Iso.circle(r: r)), with: .color(tone), lineWidth: line)
                }

            case .screenshot:
                let phone = Iso.Frame(angle: -6, z: lift)
                Iso.plate(ctx, phone, Iso.roundedRect(w: 84, h: 164, r: 14), edge: edge, line: line)
                inner(ctx, phone, w: 72, h: 148, r: 9, line: line)
                ctx.stroke(phone.path(Iso.roundedRect(w: 22, h: 6, r: 3, at: CGPoint(x: 0, y: -64))),
                           with: .color(DS.Figure.mid), lineWidth: line)
                for (y, w) in [(-36.0, 48.0), (-24, 36), (-12, 44)] { // rows on the captured screen
                    ctx.stroke(phone.path([CGPoint(x: -24, y: y), CGPoint(x: -24 + w, y: y)], closed: false),
                               with: .color(DS.Figure.mid), lineWidth: line)
                }

            case .burst:
                // Frames shot in a row, painted far to near.
                for i in 0..<4 {
                    let frame = Iso.Frame(angle: -6, dx: Double(i) * 26 - 39, dy: Double(i) * -10 + 15, z: lift + Double(i) * 4)
                    Iso.plate(ctx, frame, Iso.roundedRect(w: 112, h: 84, r: 5),
                              edge: i == 3 ? edge : DS.Figure.edge, line: line)
                    inner(ctx, frame, w: 96, h: 68, line: line)
                    if i == 3 { Iso.picture(ctx, frame, line: line) }
                }

            case .video:
                Iso.plate(ctx, print, Iso.roundedRect(w: 160, h: 108, r: 6), edge: edge, line: line)
                inner(ctx, print, w: 136, h: 64, line: line)
                for x in stride(from: -64.0, through: 64, by: 16) { // sprocket holes along both edges
                    for y in [-44.0, 44] {
                        ctx.stroke(print.path(Iso.roundedRect(w: 8, h: 6, r: 1.5, at: CGPoint(x: x, y: y))),
                                   with: .color(DS.Figure.mid), lineWidth: line)
                    }
                }
            }
        }
        .aspectRatio(5 / 4, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func inner(_ ctx: GraphicsContext, _ frame: Iso.Frame, w: Double, h: Double, r: Double = 3, line: CGFloat) {
        ctx.stroke(frame.path(Iso.roundedRect(w: w, h: h, r: r)), with: .color(DS.Figure.lo), lineWidth: line)
    }
}

#Preview {
    HStack(spacing: DS.Space.l) {
        ForEach(AssetKind.allCases, id: \.self) { KindFigure(kind: $0, lit: $0 == .video).frame(width: 160) }
    }
    .padding(DS.Space.xl).background(.paper)
}
