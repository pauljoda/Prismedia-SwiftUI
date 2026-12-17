@preconcurrency import AVFoundation
import CoreImage
import MetalKit

/// Samples AVFoundation's actual playback clock, including after a seek, without
/// replacing the item, changing its composition, or interrupting the audio stream.
@MainActor
final class AdjustedVideoRenderer: NSObject, MTKViewDelegate {
    private let player: AVPlayer
    private let device = MTLCreateSystemDefaultDevice()
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    private var commands: MTLCommandQueue?
    private var context: CIContext?
    private var values = VisualAdjustments.neutral
    private var scaling = VideoScalingMode.fit
    private var item: AVPlayerItem?
    private var output: AVPlayerItemVideoOutput?
    private var frame: CIImage?
    private var correction = VisualFrameTransform(.neutral)
    private var frameTime = CMTime.invalid
    private var displayTransform = CGAffineTransform.identity
    private var transformTask: Task<Void, Never>?
    private var visible: Bool?
    private var needsRender = true
    private weak var surface: MTKView?

    init(player: AVPlayer) {
        self.player = player
    }

    func makeView() -> MTKView {
        let view = MTKView(frame: .zero, device: device)
        surface = view
        setVisible(false)
        guard let device, let queue = device.makeCommandQueue() else { return view }
        commands = queue
        context = CIContext(mtlCommandQueue: queue, options: [.workingColorSpace: colorSpace, .cacheIntermediates: false])
        view.framebufferOnly = false
        view.colorPixelFormat = .bgra8Unorm
        view.delegate = self
        return view
    }

    func update(values: VisualAdjustments, scaling: VideoScalingMode) {
        guard self.values != values || self.scaling != scaling else { return }
        if self.values != values { correction = VisualFrameTransform(values) }
        self.values = values
        self.scaling = scaling
        needsRender = true
    }

    func disconnect() {
        surface?.isPaused = true
        surface?.delegate = nil
        attach(nil)
    }

    private func attach(_ current: AVPlayerItem?) {
        if let output { item?.remove(output) }
        output = nil
        item = current
        frame = nil
        frameTime = .invalid
        transformTask?.cancel()
        displayTransform = .identity
        setVisible(false)
        guard let current else { return }
        // Let AVFoundation supply native YUV, avoiding an extra CPU-side BGRA conversion.
        let attributes = CVPixelBufferAttributes(compatibility: .metalTexture)
        let next = AVPlayerItemVideoOutput(pixelBufferAttributes: attributes)
        next.suppressesPlayerRendering = false
        current.add(next)
        output = next
        // Direct camera files may store a landscape raster and a portrait
        // display transform. HLS can omit a loadable asset track entirely.
        transformTask = Task { [weak self] in
            guard let track = try? await current.asset.loadTracks(withMediaType: .video).first,
                let transform = try? await track.load(.preferredTransform),
                !Task.isCancelled, let self, self.item === current
            else { return }
            // Core Image has a bottom-left origin. We centre the result below.
            displayTransform = CGAffineTransform(
                a: transform.a, b: -transform.b, c: -transform.c, d: transform.d, tx: 0, ty: 0
            )
            needsRender = true
        }
    }

    private func setVisible(_ visible: Bool) {
        guard self.visible != visible else { return }
        self.visible = visible
        #if os(macOS)
            surface?.alphaValue = visible ? 1 : 0
        #else
            surface?.alpha = visible ? 1 : 0
        #endif
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        needsRender = true
    }

    func draw(in view: MTKView) {
        if player.currentItem !== item { attach(player.currentItem) }
        guard let output, let item, let context else { return }
        let time = item.currentTime()
        guard time.isNumeric else { setVisible(false); return }
        let paused = player.rate == 0
        let jumped = frameTime.isNumeric && abs((time - frameTime).seconds) > (paused ? 0.04 : 0.3)
        if output.hasNewPixelBuffer(forItemTime: time) || jumped || (frame == nil && needsRender) {
            let sample = output.pixelBufferAndDisplayTime(forItemTime: time)
            frame = sample.pixelBuffer?.withUnsafeBuffer { CIImage(cvPixelBuffer: $0) }
            frameTime = time
            needsRender = frame != nil
        }
        // Keep the last decoded sample across paused slider changes, including
        // Original comparison. No seeks or player changes are required.
        guard let frame, values != .neutral else { setVisible(false); return }
        guard needsRender, let drawable = view.currentDrawable, let command = commands?.makeCommandBuffer() else { return }

        let bounds = CGRect(origin: .zero, size: view.drawableSize)
        let upright = frame.transformed(by: displayTransform)
        let size = item.presentationSize
        let display = size.width > 0 && size.height > 0 ? size : upright.extent.size
        let sx = bounds.width / display.width
        let sy = bounds.height / display.height
        let scale = scaling == .fill ? max(sx, sy) : min(sx, sy)
        let scaleX = display.width * scale / upright.extent.width
        let scaleY = display.height * scale / upright.extent.height
        let transform = CGAffineTransform(
            a: scaleX, b: 0, c: 0, d: scaleY,
            tx: bounds.midX - upright.extent.midX * scaleX,
            ty: bounds.midY - upright.extent.midY * scaleY
        )
        let picture = correction.apply(to: upright.transformed(by: transform))
            .composited(over: CIImage(color: .black))
            .cropped(to: bounds)
        let destination = CIRenderDestination(mtlTexture: drawable.texture, commandBuffer: command)
        destination.colorSpace = colorSpace
        destination.isFlipped = true
        guard (try? context.startTask(toRender: picture, to: destination)) != nil else {
            setVisible(false)
            return
        }
        command.present(drawable)
        command.commit()
        needsRender = false
        setVisible(true)
    }
}
