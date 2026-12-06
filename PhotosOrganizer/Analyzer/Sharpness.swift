import CoreGraphics

nonisolated enum Sharpness {
    /// Variance of the 4-neighbour Laplacian over an 8-bit grey image. A blurry image has few edges,
    /// so its Laplacian stays near zero and the variance is low.
    static func laplacianVariance(_ pixels: [UInt8], width: Int, height: Int) -> Double {
        guard width > 2, height > 2, pixels.count >= width * height else { return 0 }
        var sum = 0.0
        var sumSquares = 0.0
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) {
                let i = y * width + x
                let laplacian = Double(pixels[i - 1]) + Double(pixels[i + 1]) + Double(pixels[i - width])
                    + Double(pixels[i + width]) - 4 * Double(pixels[i])
                sum += laplacian
                sumSquares += laplacian * laplacian
            }
        }
        let n = Double((width - 2) * (height - 2))
        let mean = sum / n
        return sumSquares / n - mean * mean
    }

    /// Draws the image into an 8-bit grey buffer at its own size and measures it.
    static func of(_ image: CGImage) -> Double? {
        let (width, height) = (image.width, image.height)
        var pixels = [UInt8](repeating: 0, count: width * height)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? laplacianVariance(pixels, width: width, height: height) : nil
    }
}
