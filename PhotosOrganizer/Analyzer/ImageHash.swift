import CoreGraphics

nonisolated enum ImageHash {
    /// Difference hash: shrink to 9×8 grey, one bit per pixel that is brighter than its right neighbour.
    /// Survives resizing and recompression, so the same photo saved twice hashes the same.
    static func dHash(_ image: CGImage) -> UInt64? {
        var pixels = [UInt8](repeating: 0, count: 9 * 8)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: 9, height: 8, bitsPerComponent: 8,
                                          bytesPerRow: 9, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: 9, height: 8))
            return true
        }
        return drawn ? hash(pixels) : nil
    }

    /// The hash of a 9×8 grey buffer, row by row.
    static func hash(_ pixels: [UInt8]) -> UInt64 {
        var hash: UInt64 = 0
        for y in 0..<8 {
            for x in 0..<8 {
                hash <<= 1
                if pixels[y * 9 + x] > pixels[y * 9 + x + 1] { hash |= 1 }
            }
        }
        return hash
    }
}
