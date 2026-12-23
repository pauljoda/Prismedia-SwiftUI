import CoreImage
import simd

/// Match the web player's sRGB channel math. Gamma is nonlinear, but all the
/// following operations fit in one colour matrix calculated once per slider change.
struct VisualFrameTransform {
    private let power: Double
    private let matrix: [String: CIVector]

    init(_ values: VisualAdjustments) {
        power = values.gamma
        let amount = values.saturationScale
        let luma = SIMD3<Double>(0.213, 0.715, 0.072)
        let gray = simd_double3x3(rows: [luma, luma, luma])
        let saturation = gray * (1 - amount) + matrix_identity_double3x3 * amount
        let warmth = simd_double3x3(diagonal: SIMD3(values.redScale, 1, values.blueScale))
        let angle = values.hue * .pi / 180
        // CSS hue-rotate basis, keeping luminance fixed on the neutral axis.
        let basis = simd_double3x3(rows: [
            SIMD3(-0.213, -0.715, 0.928),
            SIMD3(0.143, 0.140, -0.283),
            SIMD3(-0.787, 0.715, 0.072)
        ])
        let rotation = gray + (matrix_identity_double3x3 - gray) * cos(angle) + basis * sin(angle)
        let color = rotation * warmth * saturation
        let rows = (color * (values.brightnessScale * values.contrastScale)).transpose
        let bias = color * SIMD3<Double>(repeating: (1 - values.contrastScale) / 2)
        func vector(_ row: SIMD3<Double>) -> CIVector {
            CIVector(x: row.x, y: row.y, z: row.z, w: 0)
        }
        matrix = [
            "inputRVector": vector(rows.columns.0),
            "inputGVector": vector(rows.columns.1),
            "inputBVector": vector(rows.columns.2),
            "inputBiasVector": vector(bias)
        ]
    }

    /// Correct a frame in the context's gamma-encoded working space. Corrections stop at
    /// reference white, as they do on the web. HDR highlights already above it keep their
    /// mastered level instead of being clipped or pushed brighter.
    func apply(to frame: CIImage) -> CIImage {
        let picture = power == 1
            ? frame
            : frame.applyingFilter("CIGammaAdjust", parameters: ["inputPower": power])
        let adjusted = picture.applyingFilter("CIColorMatrix", parameters: matrix)
        let ceiling = frame.applyingFilter(
            "CIMaximumCompositing", parameters: [kCIInputBackgroundImageKey: CIImage(color: .white)]
        )
        let floor = frame.applyingFilter(
            "CIMinimumCompositing", parameters: [kCIInputBackgroundImageKey: CIImage(color: .black)]
        )
        return adjusted
            .applyingFilter("CIMinimumCompositing", parameters: [kCIInputBackgroundImageKey: ceiling])
            .applyingFilter("CIMaximumCompositing", parameters: [kCIInputBackgroundImageKey: floor])
            .cropped(to: frame.extent)
    }
}
