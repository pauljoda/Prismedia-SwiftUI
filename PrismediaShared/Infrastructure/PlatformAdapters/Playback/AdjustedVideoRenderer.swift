import AVFoundation
import Combine
import OSLog

#if canImport(UIKit)
    import UIKit
#endif

/// Connects the player's current item to the corrected picture without replacing the item,
/// changing its composition, or interrupting the audio stream. `AdjustedVideoFramePump`
/// does the per-frame work away from the main thread.
@MainActor
final class AdjustedVideoRenderer {
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "Prismedia",
        category: "VideoPlayback"
    )

    let view = AdjustedVideoLayerView(frame: .zero)
    private let player: AVPlayer
    private let pump: AdjustedVideoFramePump
    private var values = VisualAdjustments.neutral
    private var item: AVPlayerItem?
    private var output: AVPlayerItemVideoOutput?
    private var orientationTask: Task<Void, Never>?
    private var metricsTask: Task<Void, Never>?
    private var presentationSizeObservation: AnyCancellable?
    private var observations: Set<AnyCancellable> = []

    init(player: AVPlayer) {
        self.player = player
        let layer = view.displayLayer
        layer.preventsDisplaySleepDuringVideoPlayback = false
        pump = AdjustedVideoFramePump(destination: layer.sampleBufferRenderer) { [weak layer] clock in
            var presentation: CMTimebase?
            CMTimebaseCreateWithSourceTimebase(
                allocator: nil, sourceTimebase: clock, timebaseOut: &presentation
            )
            guard let presentation else { return }
            // Follow the player exactly, including pauses, seeks and speed changes.
            CMTimebaseSetRateAndAnchorTime(
                presentation, rate: 1, anchorTime: .zero, immediateSourceTime: .zero
            )
            layer?.controlTimebase = presentation
        }
        player.publisher(for: \.currentItem)
            .sink { [weak self] item in
                MainActor.assumeIsolated { self?.attach(item) }
            }
            .store(in: &observations)
        #if canImport(UIKit)
            observe(UIApplication.didEnterBackgroundNotification, suspends: true)
            observe(UIApplication.willEnterForegroundNotification, suspends: false)
        #endif
        metricsTask = Task { [weak self] in await self?.logDroppedFrames() }
    }

    func update(values: VisualAdjustments, scaling: VideoScalingMode) {
        view.displayLayer.videoGravity = scaling == .fill ? .resizeAspectFill : .resizeAspect
        guard self.values != values else { return }
        self.values = values
        // Hide at once so a comparison with the original never shows a corrected frame.
        view.displayLayer.isHidden = values == .neutral
        pump.setCorrection(values == .neutral ? nil : values)
    }

    func disconnect() {
        observations.removeAll()
        metricsTask?.cancel()
        attach(nil)
    }

    private func attach(_ current: AVPlayerItem?) {
        guard item !== current else { return }
        if let output { item?.remove(output) }
        orientationTask?.cancel()
        presentationSizeObservation = nil
        item = current
        output = nil
        guard let current else {
            pump.attach(nil, output: nil)
            return
        }
        // Let AVFoundation supply its native YUV format, avoiding an extra conversion. The original
        // keeps rendering underneath for PiP, AirPlay and sources that cannot export frames.
        let next = AVPlayerItemVideoOutput(
            outputSettings: [kCVPixelBufferMetalCompatibilityKey as String: true]
        )
        next.suppressesPlayerRendering = false
        current.add(next)
        output = next
        pump.attach(current, output: next)
        presentationSizeObservation = current.publisher(for: \.presentationSize)
            .sink { [pump] size in pump.setGeometry(presentationSize: size) }
        // Direct camera files may store a landscape raster and a portrait
        // display transform. HLS can omit a loadable asset track entirely.
        orientationTask = Task { [pump] in
            guard let track = try? await current.asset.loadTracks(withMediaType: .video).first,
                let transform = try? await track.load(.preferredTransform),
                !Task.isCancelled
            else { return }
            // Core Image has a bottom-left origin. The renderer moves the result back into place.
            pump.setGeometry(orientation: CGAffineTransform(
                a: transform.a, b: -transform.b, c: -transform.c, d: transform.d, tx: 0, ty: 0
            ))
        }
    }

    #if canImport(UIKit)
        private func observe(_ name: Notification.Name, suspends: Bool) {
            NotificationCenter.default.publisher(for: name)
                .sink { [pump] _ in pump.setSuspended(suspends) }
                .store(in: &observations)
        }
    #endif

    private func logDroppedFrames() async {
        var reported = 0
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(10))
            guard values != .neutral,
                let metrics = await view.displayLayer.sampleBufferRenderer.videoPerformanceMetrics
            else { continue }
            let dropped = metrics.numberOfDroppedFrames
            if dropped > reported {
                Self.logger.notice(
                    "Filtered picture dropped \(dropped - reported) frames (\(dropped) of \(metrics.totalNumberOfFrames) in total)"
                )
            }
            reported = dropped
        }
    }
}
