#if DEBUG
    import CoreGraphics
    import Foundation
    import ImageIO
    import UniformTypeIdentifiers

    /// Draws the photos of previews, so that they need neither a server nor files.
    struct PhotosPreviewArtwork: RemoteArtworkLoading {
        /// Sky from top to bottom and the hills in front of it.
        private static let palettes: [[(red: CGFloat, green: CGFloat, blue: CGFloat)]] = [
            [(0.16, 0.36, 0.62), (0.78, 0.88, 0.94), (0.16, 0.30, 0.24)],
            [(0.22, 0.12, 0.36), (0.96, 0.56, 0.38), (0.12, 0.10, 0.20)],
            [(0.02, 0.05, 0.16), (0.10, 0.44, 0.46), (0.02, 0.04, 0.08)],
            [(0.46, 0.62, 0.76), (0.94, 0.90, 0.80), (0.52, 0.44, 0.30)],
            [(0.36, 0.44, 0.54), (0.80, 0.82, 0.86), (0.28, 0.34, 0.42)],
        ]

        /// Path of a photo, which says everything that is needed to draw it.
        /// - Parameter shape: The photo's width as a percentage of its height.
        static func path(_ number: Int, shape: Int) -> String { "/preview/photos/\(number)/\(shape).png" }

        func data(for url: URL) async throws -> Data { try Self.png(try draw(url, side: 960)) }

        func cachedData(for url: URL) -> Data? { nil }

        func image(for url: URL, maxPixelSize: Int) async throws -> CGImage { try draw(url, side: maxPixelSize) }

        func cachedImage(for url: URL, maxPixelSize: Int) -> CGImage? { try? draw(url, side: maxPixelSize) }

        func prewarm(_ urls: [URL]) async {}

        static func png(_ image: CGImage) throws -> Data {
            let data = NSMutableData()
            guard
                let file = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
            else { throw URLError(.cannotDecodeContentData) }
            CGImageDestinationAddImage(file, image, nil)
            guard CGImageDestinationFinalize(file) else { throw URLError(.cannotDecodeContentData) }
            return data as Data
        }

        private func draw(_ url: URL, side: Int) throws -> CGImage {
            guard let shape = Int(url.deletingPathExtension().lastPathComponent), shape > 0,
                let number = Int(url.deletingLastPathComponent().lastPathComponent)
            else { throw URLError(.fileDoesNotExist) }
            let width = shape >= 100 ? side : side * shape / 100
            let height = shape >= 100 ? side * 100 / shape : side
            guard
                let context = CGContext(
                    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else { throw URLError(.cannotDecodeContentData) }
            let colors = Self.palettes[number % Self.palettes.count].map {
                CGColor(red: $0.red, green: $0.green, blue: $0.blue, alpha: 1)
            }
            let size = CGSize(width: width, height: height)
            let sky = CGGradient(colorsSpace: nil, colors: [colors[1], colors[0]] as CFArray, locations: [0.3, 1])
            if let sky {
                context.drawLinearGradient(
                    sky, start: .zero, end: CGPoint(x: 0, y: size.height), options: .drawsBeforeStartLocation)
            }
            let sun = size.height * 0.12
            let sunX = size.width * (0.2 + 0.15 * CGFloat(number % 5))
            context.setFillColor(CGColor(red: 1, green: 0.95, blue: 0.82, alpha: 0.85))
            context.fillEllipse(in: CGRect(x: sunX, y: size.height * 0.56, width: sun, height: sun))
            context.setFillColor(colors[2])
            let peak = size.width * (0.3 + 0.1 * CGFloat(number % 4))
            context.addLines(between: [
                .zero, CGPoint(x: 0, y: size.height * 0.28), CGPoint(x: peak, y: size.height * 0.52),
                CGPoint(x: size.width, y: size.height * 0.2), CGPoint(x: size.width, y: 0),
            ])
            context.fillPath()
            guard let image = context.makeImage() else { throw URLError(.cannotDecodeContentData) }
            return image
        }
    }
#endif
