import AVFoundation

/// Pulls decoded frames from AVPlayer slightly before they are due, corrects them, and queues
/// them for a specific screen refresh. The system then presents each frame on the player's clock,
/// so neither a busy main thread nor display-refresh jitter can repeat or skip one.
///
/// All mutable state is confined to `queue`.
final class AdjustedVideoFramePump: @unchecked Sendable {
    /// The system takes each frame two or three refreshes before showing it, and discards one that
    /// arrives later. That is up to 125 ms when an Apple TV runs at a film's 24 Hz, on top of the
    /// time to draw it. Still short enough that slider changes feel immediate.
    private static let lookahead = 0.3
    /// Bounds how many decoded 4K frames are held at high frame rates.
    private static let maximumQueuedFrames = 9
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
    /// Changes whenever queued frames are discarded, so a frame still being drawn is dropped too.
    private var generation = 0
    private var schedule = VideoRefreshSchedule()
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
                generation += 1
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

    /// `time` is any past refresh of the screen showing the picture, in host seconds.
    func setRefresh(time: Double, interval: Double) {
        queue.async { [self] in schedule.setRefresh(time: time, interval: interval) }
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
        generation += 1
        schedule.restart()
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
            generation += 1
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
            enqueue(source, at: alignedTime(for: shown), values: values)
            probe = max(probe, shown.seconds) + Self.scanStep / 2
        }
    }

    /// Moves a frame's timestamp, by less than one refresh, to where it cannot miss its refresh.
    private func alignedTime(for time: CMTime) -> CMTime {
        guard let clock, clock.rate != 0 else { return time }
        let host = CMClockGetHostTimeClock()
        let due = CMSyncConvertTime(time, from: clock, to: host)
        guard due.isNumeric else { return time }
        let aligned = CMTime(seconds: schedule.time(for: due.seconds), preferredTimescale: 1_000_000)
        let result = CMSyncConvertTime(aligned, from: host, to: clock)
        return result.isNumeric ? result : time
    }

    private func enqueue(_ source: CVPixelBuffer, at time: CMTime, values: VisualAdjustments) {
        let drawn = generation
        autoreleasepool {
            renderer.draw(
                source,
                at: time,
                values: values,
                orientation: orientation,
                presentationSize: presentationSize
            ) { [weak self] sample in
                guard let self, let sample else { return }
                nonisolated(unsafe) let finished = sample
                self.queue.async {
                    if drawn == self.generation { self.destination.enqueue(finished) }
                }
            }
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
