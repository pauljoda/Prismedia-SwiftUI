import CoreVideo
import Metal

/// Looks up every pixel of a biplanar YUV frame in a colour table, in one GPU pass.
///
/// Reading and writing the luma and chroma planes directly avoids the full-size RGB image and
/// second pass a general image pipeline needs, which an Apple TV cannot finish in time for 4K.
final class ColorTableRenderer {
    /// How the frame's luma and chroma map to the RGB values the table is indexed by.
    struct Encoding: Equatable {
        /// Luma weights of red and blue.
        var weights: SIMD2<Float>
        /// Texture value of black, and the range up to white.
        var luma: SIMD2<Float>
        /// Texture value of neutral chroma, and its full range.
        var chroma: SIMD2<Float>
    }

    private let device: any MTLDevice
    private let commands: any MTLCommandQueue
    private let pipeline: any MTLComputePipelineState
    private let textures: CVMetalTextureCache
    private var table: (any MTLTexture)?

    init?() {
        var cache: CVMetalTextureCache?
        guard let device = MTLCreateSystemDefaultDevice(),
            let commands = device.makeCommandQueue(),
            let library = try? device.makeLibrary(source: Self.source, options: nil),
            let function = library.makeFunction(name: "applyColorTable"),
            let pipeline = try? device.makeComputePipelineState(function: function),
            CVMetalTextureCacheCreate(nil, nil, device, nil, &cache) == kCVReturnSuccess,
            let cache
        else { return nil }
        self.device = device
        self.commands = commands
        self.pipeline = pipeline
        textures = cache
    }

    /// Half-float RGBA colours with red varying fastest.
    func setTable(_ colors: [Float16], size: Int) {
        let descriptor = MTLTextureDescriptor()
        descriptor.textureType = .type3D
        descriptor.pixelFormat = .rgba16Float
        descriptor.width = size
        descriptor.height = size
        descriptor.depth = size
        descriptor.usage = .shaderRead
        // A frame still being drawn keeps the previous table.
        table = device.makeTexture(descriptor: descriptor)
        colors.withUnsafeBytes { bytes in
            table?.replace(
                region: MTLRegionMake3D(0, 0, 0, size, size, size), mipmapLevel: 0, slice: 0,
                withBytes: bytes.baseAddress!, bytesPerRow: size * 8, bytesPerImage: size * size * 8
            )
        }
    }

    /// Draws without blocking the caller. Returns false for a frame this pass cannot read, in
    /// which case `completed` is never called. Completions arrive in drawing order.
    func draw(
        _ source: CVPixelBuffer, into target: CVPixelBuffer, completed: @escaping @Sendable () -> Void
    ) -> Bool {
        let layout = CVPixelBufferGetPixelFormatType(source)
        let tenBit = layout == kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange
            || layout == kCVPixelFormatType_420YpCbCr10BiPlanarFullRange
        guard let table, var encoding = Self.encoding(of: source),
            let luma = texture(source, plane: 0, format: tenBit ? .r16Unorm : .r8Unorm),
            let chroma = texture(source, plane: 1, format: tenBit ? .rg16Unorm : .rg8Unorm),
            let targetLuma = texture(target, plane: 0, format: .r16Unorm),
            let targetChroma = texture(target, plane: 1, format: .rg16Unorm),
            let buffer = commands.makeCommandBuffer(),
            let encoder = buffer.makeComputeCommandEncoder()
        else { return false }
        encoder.setComputePipelineState(pipeline)
        let bound = [luma, chroma, targetLuma, targetChroma]
        for (index, item) in bound.enumerated() { encoder.setTexture(CVMetalTextureGetTexture(item), index: index) }
        encoder.setTexture(table, index: 4)
        encoder.setBytes(&encoding, length: MemoryLayout<Encoding>.stride, index: 0)
        let width = pipeline.threadExecutionWidth
        encoder.dispatchThreadgroups(
            MTLSize(
                width: (CVPixelBufferGetWidthOfPlane(target, 1) + width - 1) / width,
                height: (CVPixelBufferGetHeightOfPlane(target, 1) + 7) / 8, depth: 1
            ),
            threadsPerThreadgroup: MTLSize(width: width, height: 8, depth: 1)
        )
        encoder.endEncoding()
        // The textures and frames must outlive the GPU's use of them.
        let held = Held(textures: bound, buffers: [source, target])
        buffer.addCompletedHandler { _ in withExtendedLifetime(held) { completed() } }
        buffer.commit()
        return true
    }

    private static func encoding(of buffer: CVPixelBuffer) -> Encoding? {
        let matrix = CVBufferCopyAttachment(buffer, kCVImageBufferYCbCrMatrixKey, nil) as? String
        let known: [String: SIMD2<Float>] = [
            kCVImageBufferYCbCrMatrix_ITU_R_2020 as String: [0.2627, 0.0593],
            kCVImageBufferYCbCrMatrix_ITU_R_709_2 as String: [0.2126, 0.0722],
            kCVImageBufferYCbCrMatrix_ITU_R_601_4 as String: [0.299, 0.114]
        ]
        guard let weights = known[matrix ?? kCVImageBufferYCbCrMatrix_ITU_R_709_2 as String] else { return nil }
        switch CVPixelBufferGetPixelFormatType(buffer) {
        // Ten-bit samples sit in the high bits of sixteen.
        case kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange:
            return Encoding(
                weights: weights, luma: [64, 876] * 64 / 65535, chroma: [512, 896] * 64 / 65535
            )
        case kCVPixelFormatType_420YpCbCr10BiPlanarFullRange:
            return Encoding(
                weights: weights, luma: [0, 1023] * 64 / 65535, chroma: [512, 1023] * 64 / 65535
            )
        case kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange:
            return Encoding(weights: weights, luma: [16, 219] / 255, chroma: [128, 224] / 255)
        case kCVPixelFormatType_420YpCbCr8BiPlanarFullRange:
            return Encoding(weights: weights, luma: [0, 1], chroma: [128 / 255, 1])
        default: return nil
        }
    }

    private struct Held: @unchecked Sendable {
        let textures: [CVMetalTexture]
        let buffers: [CVPixelBuffer]
    }

    private func texture(_ buffer: CVPixelBuffer, plane: Int, format: MTLPixelFormat) -> CVMetalTexture? {
        var texture: CVMetalTexture?
        let usage = MTLTextureUsage([.shaderRead, .shaderWrite]).rawValue
        CVMetalTextureCacheCreateTextureFromImage(
            nil, textures, buffer, [kCVMetalTextureUsage: usage] as CFDictionary, format,
            CVPixelBufferGetWidthOfPlane(buffer, plane), CVPixelBufferGetHeightOfPlane(buffer, plane),
            plane, &texture
        )
        return texture
    }

    private static let source = """
        #include <metal_stdlib>
        using namespace metal;

        struct Encoding { float2 weights; float2 luma; float2 chroma; };

        // One invocation covers a 2x2 block of luma and the chroma sample it shares.
        kernel void applyColorTable(
            texture2d<float> luma [[texture(0)]],
            texture2d<float> chroma [[texture(1)]],
            texture2d<float, access::write> outLuma [[texture(2)]],
            texture2d<float, access::write> outChroma [[texture(3)]],
            texture3d<half> table [[texture(4)]],
            constant Encoding &e [[buffer(0)]],
            uint2 position [[thread_position_in_grid]]
        ) {
            if (position.x >= outChroma.get_width() || position.y >= outChroma.get_height()) { return; }
            constexpr sampler lookup(filter::linear, address::clamp_to_edge);
            const float size = table.get_width();
            const float2 k = e.weights;
            const float green = 1 - k.x - k.y;
            const float2 c = (chroma.read(position).rg - e.chroma.x) / e.chroma.y;
            const float red = 2 * (1 - k.x) * c.y;
            const float blue = 2 * (1 - k.y) * c.x;
            const float3 offset = float3(red, -(k.x * red + k.y * blue) / green, blue);
            float3 sum = 0;
            for (uint i = 0; i < 4; i++) {
                const uint2 pixel = position * 2 + uint2(i & 1, i >> 1);
                const float y = (luma.read(pixel).r - e.luma.x) / e.luma.y;
                const float3 rgb = saturate(y + offset);
                const float3 result = float3(table.sample(lookup, (rgb * (size - 1) + 0.5) / size).rgb);
                sum += result;
                const float corrected = dot(result, float3(k.x, green, k.y));
                outLuma.write(float4((64 + 876 * corrected) * 64 / 65535), pixel);
            }
            sum /= 4;
            const float y = dot(sum, float3(k.x, green, k.y));
            const float2 result = float2((sum.b - y) / (2 * (1 - k.y)), (sum.r - y) / (2 * (1 - k.x)));
            outChroma.write(float4((512 + 896 * result) * 64 / 65535, 0, 0), position);
        }
        """
}
