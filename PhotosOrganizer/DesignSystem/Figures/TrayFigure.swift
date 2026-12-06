import SwiftUI

/// An empty tray: a solid with a rim and a bare floor. For "nothing staged" moments.
/// Silhouette bright, one dim crease at the rim, the floor seen through the opening.
struct TrayFigure: View {
    var body: some View {
        Canvas { ctx, size in
            let line = Iso.fit(&ctx, size)
            let tray = Iso.Frame(angle: -8, z: 24)
            let rim = 18.0
            let outer = Iso.roundedRect(w: 184, h: 124, r: 12)
            let opening = Iso.roundedRect(w: 166, h: 106, r: 6)

            let silhouette = Iso.path(Iso.hull(tray.points(outer) + tray.points(outer, dz: rim)))
            ctx.fill(silhouette, with: .color(DS.Figure.plate))
            ctx.stroke(silhouette, with: .color(DS.Figure.hi), lineWidth: line)

            let hole = tray.path(opening, dz: rim)
            ctx.stroke(tray.path(outer, dz: rim), with: .color(DS.Figure.lo), lineWidth: line) // the crease
            ctx.stroke(hole, with: .color(DS.Figure.mid), lineWidth: line)
            ctx.drawLayer { inside in // the floor, seen only through the opening
                inside.clip(to: hole)
                inside.stroke(tray.path(opening, dz: 3), with: .color(DS.Figure.lo), lineWidth: line)
            }
        }
        .aspectRatio(5 / 4, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

#Preview {
    TrayFigure().frame(width: 320).padding(DS.Space.xl).background(.paper)
}
