/// Assigns each video frame to one screen refresh.
///
/// A frame that falls due just as the screen refreshes can land on either side of it, so tiny
/// timing differences show some frames twice and skip others. That made corrected video choppy
/// or smooth depending on where playback happened to start. Aiming between two refreshes, and
/// staying in step with the previous frame, removes that chance.
struct VideoRefreshSchedule {
    /// Host time of one refresh, and the time between refreshes.
    private var refresh: (time: Double, interval: Double)?
    private var previous: (due: Double, slot: Double)?

    mutating func setRefresh(time: Double, interval: Double) {
        guard interval > 0 else { return }
        if let refresh, let previous {
            // Slots count from the reference refresh, so carry the previous frame's over.
            let shown = refresh.time + previous.slot * refresh.interval
            self.previous = (previous.due, ((shown - time) / interval).rounded())
        }
        refresh = (time, interval)
    }

    /// Forget the previous frame after a seek or a pause.
    mutating func restart() { previous = nil }

    /// Returns when to hand over a frame that is due at `due`, both in host seconds.
    mutating func time(for due: Double) -> Double {
        guard let refresh else { return due }
        let exact = (due - refresh.time) / refresh.interval
        var slot = exact.rounded()
        if let previous {
            let step = (due - previous.due) / refresh.interval
            let whole = step.rounded()
            // The video runs at the screen's rate or a fraction of it: keep an even cadence until
            // the two clocks have drifted most of a refresh apart.
            if whole >= 1, abs(step - whole) < 0.2, abs(previous.slot + whole - exact) < 0.9 {
                slot = previous.slot + whole
            }
        }
        previous = (due, slot)
        return refresh.time + (slot - 0.5) * refresh.interval
    }
}
