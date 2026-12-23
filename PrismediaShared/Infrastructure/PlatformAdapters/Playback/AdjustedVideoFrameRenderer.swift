import AVFoundation
import CoreImage

/// Draws one corrected frame into a 10-bit video buffer carrying the source's colour tags,
/// so the system presents HDR and SDR sources the same way it presents the original.
///
/// Converting every pixel of a 4K HDR frame into a working space and back is too slow for an
/// Apple TV, so the whole correction is baked into a colour lookup table when it changes.
/// `ColorTableRenderer` applies it. Core Image covers rotated, stretched and unusual sources.
/// Confined to the frame pump's queue.
final class AdjustedVideoFrameRenderer {
    private let colorKeys = [
        kCVImageBufferColorPrimariesKey, kCVImageBufferTransferFunctionKey, kCVImageBufferYCbCrMatrixKey,
        kCVImageBufferMasteringDisplayColorVolumeKey, kCVImageBufferContentLightLevelInfoKey
    ]
    private let standardColor: [CFString: CFTypeRef] = [
        kCVImageBufferColorPrimariesKey: kCVImageBufferColorPrimaries_ITU_R_709_2,
        kCVImageBufferTransferFunctionKey: kCVImageBufferTransferFunction_ITU_R_709_2,
        kCVImageBufferYCbCrMatrixKey: kCVImageBufferYCbCrMatrix_ITU_R_709_2
    ]

    private static let tableSize = 64
    private let direct = ColorTableRenderer()

    /// No colour management: frames are looked up and written back in their own encoding.
    private let context = CIContext(options: [
        .workingColorSpace: NSNull(), .workingFormat: CIFormat.RGBAh, .cacheIntermediates: false
    ])
    private var table = Data()
    private var tableValues: VisualAdjustments?
    private var tableColorSpace: CGColorSpace?
    private lazy var lattice = Self.makeLattice()
    private lazy var standardBaking = Self.makeBakingContext(CGColorSpace.extendedSRGB)
    private lazy var wideBaking = Self.makeBakingContext(CGColorSpace.extendedDisplayP3)
    private var pool: CVPixelBufferPool?
    private var poolSize = CGSize.zero

    /// Hands back the finished frame once the GPU has drawn it.
    func draw(
        _ source: CVPixelBuffer,
        at time: CMTime,
        values: VisualAdjustments,
        orientation: CGAffineTransform,
        presentationSize: CGSize,
        completed: @escaping @Sendable (CMSampleBuffer?) -> Void
    ) {
        let upright = CIImage(cvPixelBuffer: source, options: [.colorSpace: NSNull()])
            .transformed(by: orientation)
        let size = Self.outputSize(for: upright.extent.size, presentationSize: presentationSize)
        guard let target = makeBuffer(size: size) else { return completed(nil) }

        let colors = colorAttachments(of: source)
        for key in colorKeys {
            if let value = colors[key] {
                CVBufferSetAttachment(target, key, value, .shouldPropagate)
            } else {
                CVBufferRemoveAttachment(target, key)
            }
        }
        guard let colorSpace = CVImageBufferCreateColorSpaceFromAttachments(colors as CFDictionary)?
            .takeRetainedValue()
        else { return completed(nil) }
        updateTable(values: values, colorSpace: colorSpace, transfer: colors[kCVImageBufferTransferFunctionKey])
        guard let wrapped = Self.wrap(target, at: time) else { return completed(nil) }
        nonisolated(unsafe) let sample = wrapped

        let isPlain = orientation == .identity && size.width == upright.extent.width
            && size.height == upright.extent.height
        if isPlain, direct?.draw(source, into: target, completed: { completed(sample) }) == true { return }

        let placed = upright
            .transformed(by: CGAffineTransform(
                translationX: -upright.extent.minX, y: -upright.extent.minY
            ))
            .transformed(by: CGAffineTransform(
                scaleX: size.width / upright.extent.width, y: size.height / upright.extent.height
            ))
        let picture = placed.applyingFilter("CIColorCube", parameters: [
            "inputCubeDimension": Self.tableSize, "inputCubeData": table
        ])
        context.render(
            picture, to: target, bounds: CGRect(origin: .zero, size: size), colorSpace: nil
        )
        completed(sample)
    }

    /// Keep the decoded resolution, but resolve non-square pixels to the shape AVPlayer presents.
    private static func outputSize(for decoded: CGSize, presentationSize: CGSize) -> CGSize {
        var width = decoded.width
        if presentationSize.width > 0, presentationSize.height > 0 {
            let aspect = presentationSize.width / presentationSize.height
            // Encoders pad to whole blocks, so ignore a difference that is only padding.
            if abs(aspect / (decoded.width / decoded.height) - 1) > 0.02 { width = decoded.height * aspect }
        }
        // Chroma is stored at half resolution.
        return CGSize(width: (width / 2).rounded() * 2, height: (decoded.height / 2).rounded() * 2)
    }

    private func colorAttachments(of source: CVPixelBuffer) -> [CFString: CFTypeRef] {
        var colors: [CFString: CFTypeRef] = [:]
        for key in colorKeys { colors[key] = CVBufferCopyAttachment(source, key, nil) }
        return colors.merging(standardColor) { tagged, _ in tagged }
    }

    /// Run the correction once over a lattice of every colour the source can encode.
    private func updateTable(values: VisualAdjustments, colorSpace: CGColorSpace, transfer: CFTypeRef?) {
        guard tableValues != values || tableColorSpace != colorSpace else { return }
        let count = Self.tableSize
        let size = CGSize(width: count, height: count * count)
        let rowBytes = count * 4 * MemoryLayout<Float>.size
        let transfer = transfer as? String
        let isHDR = transfer == kCVImageBufferTransferFunction_SMPTE_ST_2084_PQ as String
            || transfer == kCVImageBufferTransferFunction_ITU_R_2100_HLG as String
        // Both use the sRGB curve. The wider extended space leaves HDR colours and highlights intact.
        let baking = isHDR ? wideBaking : standardBaking
        let source = CIImage(
            bitmapData: lattice,
            bytesPerRow: rowBytes, size: size, format: .RGBAf, colorSpace: colorSpace
        )
        table = Data(count: rowBytes * count * count)
        table.withUnsafeMutableBytes { bytes in
            baking.render(
                VisualFrameTransform(values).apply(to: source),
                toBitmap: bytes.baseAddress!,
                rowBytes: rowBytes,
                bounds: CGRect(origin: .zero, size: size),
                format: .RGBAf,
                colorSpace: colorSpace
            )
        }
        table.withUnsafeBytes { bytes in
            direct?.setTable(bytes.bindMemory(to: Float.self).map(Float16.init), size: count)
        }
        tableValues = values
        tableColorSpace = colorSpace
    }

    private static func makeBakingContext(_ working: CFString) -> CIContext {
        CIContext(options: [.workingColorSpace: CGColorSpace(name: working)!, .workingFormat: CIFormat.RGBAf])
    }

    /// Every lattice colour with red varying fastest, as the lookup filter expects.
    private static func makeLattice() -> Data {
        let levels = (0..<tableSize).map { Float($0) / Float(tableSize - 1) }
        var colors: [Float] = []
        colors.reserveCapacity(tableSize * tableSize * tableSize * 4)
        for blue in levels {
            for green in levels {
                for red in levels { colors += [red, green, blue, 1] }
            }
        }
        return colors.withUnsafeBytes { Data($0) }
    }

    private func makeBuffer(size: CGSize) -> CVPixelBuffer? {
        if pool == nil || poolSize != size {
            let attributes: [CFString: Any] = [
                kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
                kCVPixelBufferWidthKey: Int(size.width),
                kCVPixelBufferHeightKey: Int(size.height),
                kCVPixelBufferMetalCompatibilityKey: true,
                kCVPixelBufferIOSurfacePropertiesKey: [CFString: Any]()
            ]
            pool = nil
            CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &pool)
            poolSize = size
        }
        guard let pool else { return nil }
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
        return buffer
    }

    private static func wrap(_ buffer: CVPixelBuffer, at time: CMTime) -> CMSampleBuffer? {
        guard let format = try? CMVideoFormatDescription(imageBuffer: buffer) else { return nil }
        return try? CMSampleBuffer(
            imageBuffer: buffer,
            formatDescription: format,
            sampleTiming: CMSampleTimingInfo(
                duration: .invalid, presentationTimeStamp: time, decodeTimeStamp: .invalid
            )
        )
    }
}
