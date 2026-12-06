import SwiftUI

/// The app icon: the photo stack on paper, in Apple's icon grid (an 824pt body on a 1024pt canvas).
/// The asset catalog's PNGs are rendered from this, one per size.
struct AppIconArt: View {
    let side: CGFloat

    var body: some View {
        let unit = side / 1024
        let shape = RoundedRectangle(cornerRadius: 185 * unit, style: .continuous)
        // About 9px at 1024 and never under 1px, so the lines survive at 16px.
        let stroke = max(1, side / 110)
        shape.fill(.paper)
            .overlay(shape.strokeBorder(.hairline, lineWidth: max(1, 4 * unit)))
            .overlay {
                // The figure's view box has wide margins, so the drawing overflows the body to fill it,
                // and rises because the stack sits below the view box's centre.
                PhotoStackDrawing(fan: 0, frames: side <= 64 ? 2 : 4, lineScale: stroke / DS.Stroke.figure)
                    .frame(width: 1050 * unit, height: 840 * unit)
                    .offset(y: -58 * unit)
            }
            .frame(width: 824 * unit, height: 824 * unit)
            .frame(width: side, height: side)
    }
}
