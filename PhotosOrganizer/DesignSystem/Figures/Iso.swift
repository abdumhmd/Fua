import SwiftUI

/// Hairline's 2:1 isometric camera on a 400 × 320 view box, shared by every figure.
enum Iso {
    static let viewBox = CGSize(width: 400, height: 320)
    static let scale = 1.25
    static let center = CGPoint(x: 200, y: 200)

    /// A flat part lying on the ground plane, turned and lifted.
    struct Frame {
        var angle = 0.0 // in-plane rotation, degrees
        var dx = 0.0    // slide along x
        var dy = 0.0    // slide along y
        var z = 0.0     // height above the ground plane

        func points(_ local: [CGPoint], dz: Double = 0) -> [CGPoint] {
            let a = angle * .pi / 180
            return local.map { p in
                project(p.x * cos(a) - p.y * sin(a) + dx, p.x * sin(a) + p.y * cos(a) + dy, z + dz)
            }
        }

        func path(_ local: [CGPoint], dz: Double = 0, closed: Bool = true) -> Path {
            Iso.path(points(local, dz: dz), closed: closed)
        }
    }

    static func project(_ x: Double, _ y: Double, _ z: Double) -> CGPoint {
        let k = cos(Double.pi / 4) * scale
        return CGPoint(x: center.x + (x - y) * k, y: center.y + (x + y) * k * 0.5 - z * scale)
    }

    static func path(_ points: [CGPoint], closed: Bool = true) -> Path {
        var path = Path()
        path.addLines(points)
        if closed { path.closeSubpath() }
        return path
    }

    /// Convex hull (monotone chain): the silhouette of a solid is the hull of its top and base rings.
    static func hull(_ points: [CGPoint]) -> [CGPoint] {
        let sorted = points.sorted { ($0.x, $0.y) < ($1.x, $1.y) }
        guard sorted.count > 2 else { return sorted }
        func cross(_ o: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }
        var lower: [CGPoint] = [], upper: [CGPoint] = []
        for p in sorted {
            while lower.count >= 2 && cross(lower[lower.count - 2], lower[lower.count - 1], p) <= 0 { lower.removeLast() }
            lower.append(p)
        }
        for p in sorted.reversed() {
            while upper.count >= 2 && cross(upper[upper.count - 2], upper[upper.count - 1], p) <= 0 { upper.removeLast() }
            upper.append(p)
        }
        return Array(lower.dropLast() + upper.dropLast())
    }

    /// A rounded rectangle centred on the origin, four steps per corner.
    static func roundedRect(w: Double, h: Double, r: Double, at c: CGPoint = .zero) -> [CGPoint] {
        let corners = [(w / 2 - r, h / 2 - r), (-w / 2 + r, h / 2 - r), (-w / 2 + r, -h / 2 + r), (w / 2 - r, -h / 2 + r)]
        return corners.enumerated().flatMap { n, corner in
            (0...4).map { k in
                let a = (Double(n) * 90 + Double(k) * 22.5) * .pi / 180
                return CGPoint(x: c.x + corner.0 + r * cos(a), y: c.y + corner.1 + r * sin(a))
            }
        }
    }

    static func circle(r: Double, at c: CGPoint = .zero) -> [CGPoint] {
        roundedRect(w: r * 2, h: r * 2, r: r, at: c)
    }

    /// Scales a canvas to the view box and returns the line width that draws 0.9pt on screen.
    static func fit(_ ctx: inout GraphicsContext, _ size: CGSize) -> CGFloat {
        let s = size.width / viewBox.width
        ctx.scaleBy(x: s, y: s)
        return DS.Stroke.figure / s
    }

    /// A thin plate: its thickness first, then the opaque face, so it hides what is behind it.
    static func plate(_ ctx: GraphicsContext, _ frame: Frame, _ outline: [CGPoint], edge: Color, line: CGFloat) {
        let under = frame.path(outline, dz: -2.5)
        ctx.fill(under, with: .color(DS.Figure.plate))
        ctx.stroke(under, with: .color(DS.Figure.lo), lineWidth: line)
        let face = frame.path(outline)
        ctx.fill(face, with: .color(DS.Figure.plate))
        ctx.stroke(face, with: .color(edge), lineWidth: line)
    }

    /// The picture on a print: hills on a horizon, and a sun.
    static func picture(_ ctx: GraphicsContext, _ frame: Frame, line: CGFloat) {
        let hills = [(-64.0, 0.0), (-40, -12), (-24, -4), (0, -22), (28, 0), (64, -8)]
        ctx.stroke(frame.path(hills.map { CGPoint(x: $0.0, y: $0.1 + 24) }, closed: false),
                   with: .color(DS.Figure.mid), lineWidth: line)
        ctx.stroke(frame.path(circle(r: 8, at: CGPoint(x: 36, y: -24))), with: .color(DS.Figure.mid), lineWidth: line)
    }
}
