import AVFoundation

/// Pulls decoded frames from AVPlayer slightly before they are due, corrects them, and queues
/// them with their own timestamps. The system then presents each frame on the player's clock,
/// so neither a busy main thread nor display-refresh jitter can repeat or skip one.
///
/// All mutable state is confined to `queue`.
final class AdjustedVideoFramePump: @unchecked Sendable {
    /// Long enough to absorb a slow frame, short enough that slider changes feel immediate.
    private static let lookahead = 0.15
    /// Bounds how many decoded 4K frames are held at high frame rates.
    private static let maximumQueuedFrames = 4
    /// Finer than any supported frame duration, so scanning ahead cannot step over a frame.
    private static let scanStep = 1.0 / 130
    private static let interval = DispatchTimeInterval.milliseconds(12)

    private let queue = DispatchQueue(label: "Prismedia.AdjustedVideo", qos: .userInteractive)
    private let destination: AVSampleBufferVideoRenderer
    private let clockDidChange: @MainActor @Sendable (CMTimebase) -> Void
    private let renderer = AdjustedVideoFrameRenderer()
    private var timer: (any DispatchSourceTimer)?
    private var item: AVPlayerItem?
    private var output: AVPlayerItemVideoOutput?
    private var values: VisualAdjustments?
    private var orientation = CGAffineTransform.identity
    private var presentationSize = CGSize.zero
    private var clock: CMTimebase?
    private var clockIsInstalled = false
    /// The frame on screen and those queued after it. AVPlayer hands each frame over only once,
    /// so these are kept to redraw when a correction changes while paused.
    private var frames: [(source: CVPixelBuffer, time: CMTime)] = []
    private var previousTime = 0.0
    private var needsRedraw = false
    private var isSuspended = false

    init(
        destination: AVSampleBufferVideoRenderer,
        clockDidChange: @escaping @MainActor @Sendable (CMTimebase) -> Void
    ) {
        self.destination = destination
        self.clockDidChange = clockDidChange
    }

    func attach(_ item: AVPlayerItem?, output: AVPlayerItemVideoOutput?) {
        queue.async { [self] in
            self.item = item
            self.output = output
            orientation = .identity
            presentationSize = .zero
            clock = nil
            clockIsInstalled = false
            restart(removingImage: true)
            updateTimer()
        }
    }

    /// Pass nil to stop correcting and reveal the original underneath.
    func setCorrection(_ values: VisualAdjustments?) {
        queue.async { [self] in
            let wasActive = self.values != nil
            self.values = values
            needsRedraw = true
            if values == nil {
                // Keep the source frames so a paused comparison with the original can switch back.
                destination.flush(removingDisplayedImage: true, completionHandler: nil)
            } else if !wasActive, let clock, clock.rate != 0 {
                restart(removingImage: false)
            }
            updateTimer()
        }
    }

    func setGeometry(orientation: CGAffineTransform? = nil, presentationSize: CGSize? = nil) {
        queue.async { [self] in
            if let orientation { self.orientation = orientation }
            if let presentationSize { self.presentationSize = presentationSize }
            needsRedraw = true
        }
    }

    /// GPU work is not permitted while the app is in the background.
    func setSuspended(_ suspended: Bool) {
        queue.async { [self] in
            isSuspended = suspended
            if !suspended { restart(removingImage: false) }
            updateTimer()
        }
    }

    private func updateTimer() {
        guard values != nil, output != nil, !isSuspended else {
            timer?.cancel()
            timer = nil
            return
        }
        guard timer == nil else { return }
        let next = DispatchSource.makeTimerSource(queue: queue)
        next.schedule(deadline: .now(), repeating: Self.interval, leeway: .milliseconds(2))
        next.setEventHandler { [weak self] in self?.advance() }
        timer = next
        next.resume()
    }

    private func restart(removingImage: Bool) {
        frames.removeAll()
        needsRedraw = true
        if removingImage {
            destination.flush(removingDisplayedImage: true, completionHandler: nil)
        } else {
            destination.flush()
        }
    }

    private func advance() {
        guard let item, let output, let values, let clock = item.timebase else { return }
        guard installClock(clock) else { return }
        let now = clock.time.seconds
        guard now.isFinite else { return }
        // A seek leaves queued frames belonging to the old position.
        let isStale = frames.last.map { now > $0.time.seconds + 1 } ?? false
        if now < previousTime - 0.05 || isStale
            || destination.status == .failed || destination.requiresFlushToResumeDecoding
        {
            restart(removingImage: false)
        }
        previousTime = now
        while frames.count > 1, frames[1].time.seconds <= now { frames.removeFirst() }

        queueUpcomingFrames(from: now, rate: clock.rate, output: output, values: values)

        // Paused, so no new frame will pick up a slider change.
        if needsRedraw, clock.rate == 0, !frames.isEmpty {
            destination.flush()
            for frame in frames { enqueue(frame.source, at: frame.time, values: values) }
            needsRedraw = false
        }
    }

    private func queueUpcomingFrames(
        from now: Double, rate: Double, output: AVPlayerItemVideoOutput, values: VisualAdjustments
    ) {
        let horizon = now + Self.lookahead * max(0, rate)
        var probe = max(frames.last.map { $0.time.seconds + Self.scanStep / 2 } ?? now, now)
        while probe <= horizon, frames.count <= Self.maximumQueuedFrames {
            let time = CMTime(seconds: probe, preferredTimescale: 90_000)
            var shown = CMTime.invalid
            guard output.hasNewPixelBuffer(forItemTime: time),
                let source = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: &shown)
            else {
                probe += Self.scanStep
                continue
            }
            if !shown.isNumeric { shown = time }
            frames.append((source, shown))
            enqueue(source, at: shown, values: values)
            probe = max(probe, shown.seconds) + Self.scanStep / 2
        }
    }

    private func enqueue(_ source: CVPixelBuffer, at time: CMTime, values: VisualAdjustments) {
        autoreleasepool {
            guard let sample = renderer.sampleBuffer(
                from: source,
                at: time,
                values: values,
                orientation: orientation,
                presentationSize: presentationSize
            ) else { return }
            destination.enqueue(sample)
        }
    }

    /// Present on the player's clock. Hold frames back until the layer has adopted it.
    private func installClock(_ next: CMTimebase) -> Bool {
        if clock === next { return clockIsInstalled }
        clock = next
        clockIsInstalled = false
        Task { @MainActor [self] in
            clockDidChange(next)
            queue.async { [self] in
                if clock === next { clockIsInstalled = true }
            }
        }
        return false
    }
}
