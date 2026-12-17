import Foundation
import Observation

/// Owns queue and transport decisions while delegating media I/O to a platform engine.
@Observable
@MainActor
public final class MusicPlayerController {
    public private(set) var queue: MusicQueue
    public private(set) var isPlaying = false
    /// Only the music detail that started this queue owns its transport action.
    private(set) var musicDetailID: UUID?
    public private(set) var errorMessage: String?
    public private(set) var context: MusicPlaybackContext?
    public private(set) var elapsedTime = 0.0
    public private(set) var resolvedTrackDuration = 0.0
    public private(set) var isPlaybackAdvancing = false
    public private(set) var playbackRate: Float = 1

    /// Narrow bridge for MediaPlayer publication. UI observation remains
    /// property-granular through `@Observable`.
    @ObservationIgnored public var onNowPlayingStateChanged: (() -> Void)?

    private let engine: any AudioPlaybackEngine
    private let service: any MusicPlaybackServicing
    private let playbackClock: any MusicPlaybackClock
    private let stateStore: (any MusicPlaybackStatePersisting)?
    private var preferences: MusicPlaybackPreferences
    private var lastPersistedElapsedTime = 0.0
    private var didAttemptRestoration = false
    private var mappedProgressCompleted = false
    private var pendingPlaybackReport: Task<Void, Never>?
    private var loadedTrackID: MusicTrack.ID?
    private var resumesWhenPlaybackBecomesAvailable = false
    private var activeQueueID = UUID()
    private var currentTrackRequestedAt: TimeInterval?
    private var consumptionActivityClock = ConsumptionActivityClock()
    private var accessedConsumptionEntityID: UUID?
    /// File position of the previous progress report while playback runs uninterrupted; nil after a
    /// seek or a new item, so a seek never reads as playback running past a chapter end.
    private var lastProgressFileTime: Double?

    private static let quickSkipThreshold: TimeInterval = 10
    /// Largest gap between consecutive progress reports that still counts as continuous playback.
    private static let continuousProgressWindow: TimeInterval = 2

    public convenience init(
        engine: any AudioPlaybackEngine,
        service: any MusicPlaybackServicing,
        queue: MusicQueue = MusicQueue(tracks: []),
        stateStore: (any MusicPlaybackStatePersisting)? = nil,
        context: MusicPlaybackContext? = nil
    ) {
        self.init(
            engine: engine,
            service: service,
            playbackClock: SystemMusicPlaybackClock(),
            queue: queue,
            stateStore: stateStore,
            context: context
        )
    }

    init(
        engine: any AudioPlaybackEngine,
        service: any MusicPlaybackServicing,
        playbackClock: any MusicPlaybackClock,
        queue: MusicQueue = MusicQueue(tracks: []),
        stateStore: (any MusicPlaybackStatePersisting)? = nil,
        context: MusicPlaybackContext? = nil
    ) {
        self.engine = engine
        self.service = service
        self.playbackClock = playbackClock
        self.queue = queue
        self.stateStore = stateStore
        self.context = context
        preferences = stateStore?.loadPreferences() ?? MusicPlaybackPreferences(queue: queue)
    }

    public var currentTrack: MusicTrack? {
        queue.currentTrack
    }

    public var currentQueueID: UUID {
        activeQueueID
    }

    public var currentTrackDuration: Double {
        let duration =
            resolvedTrackDuration > 0
            ? resolvedTrackDuration
            : currentTrack?.duration ?? 0
        return max(duration, elapsedTime, 1)
    }

    /// Whether each file's embedded chapters play as their own entries. Only queues whose source order
    /// carries meaning (audiobooks) split their files; music plays every file whole.
    public var playsChapters: Bool {
        context?.preservesQueueOrder == true
    }

    /// Embedded chapter spans of the current file, measured against its loaded duration.
    public var currentChapters: [MusicChapterSpan] {
        guard playsChapters else { return [] }
        return MusicChapterSpan.spans(of: currentTrack, duration: resolvedTrackDuration)
    }

    /// The chapter playing now, or nil when the current file plays whole.
    public var currentChapter: MusicChapterSpan? {
        MusicChapterSpan.span(in: currentChapters, at: elapsedTime)
    }

    /// Title of the entry playing: its chapter, else its file.
    public var entryTitle: String? {
        currentChapter?.title ?? currentTrack?.title
    }

    /// The entry playing at `fileTime` of the current file: its chapter, else the whole file.
    /// `fileDuration` defaults to the current file's known length.
    public func entryPosition(atFileTime fileTime: Double, fileDuration: Double? = nil) -> MusicEntryPosition {
        MusicEntryPosition(
            spans: currentChapters,
            fileTime: fileTime,
            fileDuration: fileDuration ?? currentTrackDuration
        )
    }

    /// Entries queued after the one playing, in play order: the current file's later chapters first.
    public var upNextEntries: [MusicQueueEntry] {
        guard playsChapters else { return queue.upcomingEntries }
        var entries: [MusicQueueEntry] = []
        if let currentTrack, let currentChapter {
            entries += currentChapters.dropFirst(currentChapter.index + 1)
                .map { MusicQueueEntry(track: currentTrack, chapter: $0) }
        }
        for track in queue.upNextTracks {
            let chapters = MusicChapterSpan.spans(of: track)
            entries +=
                chapters.isEmpty
                ? [MusicQueueEntry(track: track, chapter: nil)]
                : chapters.map { MusicQueueEntry(track: track, chapter: $0) }
        }
        return entries
    }

    /// Whether Next has somewhere to go: a later chapter of this file, or the queue's next item.
    public var canSkipToNext: Bool {
        nextChapter != nil || queue.canGoNext
    }

    /// Whether Previous has somewhere to go: a chapter of this file, or the queue's previous item.
    public var canSkipToPrevious: Bool {
        previousChapterStart(at: elapsedTime) != nil || queue.canGoPrevious
    }

    private var nextChapter: MusicChapterSpan? {
        guard let currentChapter else { return nil }
        let chapters = currentChapters
        return currentChapter.index + 1 < chapters.count ? chapters[currentChapter.index + 1] : nil
    }

    func playMusicDetail(
        _ detailID: UUID,
        tracks: [MusicTrack],
        startingAt trackID: UUID? = nil,
        queueMode: MusicQueueStartMode
    ) {
        guard tracks.contains(where: { $0.isPlayable && (trackID == nil || trackID == $0.id) }) else { return }
        preparePlayback(tracks: tracks, startingAt: trackID, queueMode: queueMode)
        musicDetailID = detailID
        resume()
    }

    public func play(
        tracks: [MusicTrack],
        startingAt trackID: UUID? = nil,
        queueMode: MusicQueueStartMode = .preferred,
        context: MusicPlaybackContext? = nil,
        startSeconds: Double = 0
    ) {
        guard tracks.contains(where: \.isPlayable) else { return }
        preparePlayback(
            tracks: tracks,
            startingAt: trackID,
            queueMode: queueMode,
            context: context,
            startSeconds: startSeconds
        )
        resume()
    }

    @discardableResult
    public func preparePlayback(
        tracks: [MusicTrack],
        startingAt trackID: UUID? = nil,
        queueMode: MusicQueueStartMode = .preferred,
        context: MusicPlaybackContext? = nil,
        startSeconds: Double = 0
    ) -> UUID {
        let tracks = tracks.filter(\.isPlayable)
        guard !tracks.isEmpty else { return activeQueueID }
        reportOutgoingPosition(stopsActivity: true)
        if currentTrack != nil { engine.pause() }
        var previousQueue = queue
        if previousQueue.currentTrack != nil {
            previousQueue.recordCurrentTrackInHistory()
        }
        queue = MusicQueue(
            tracks: tracks,
            startingAt: trackID,
            history: previousQueue.history
        )
        activeQueueID = UUID()
        musicDetailID = nil
        let preservesPlaybackRate =
            context?.supportsPlaybackRate == true
            && context?.playbackOwnerEntityID == self.context?.playbackOwnerEntityID
        if !preservesPlaybackRate, playbackRate != 1 {
            playbackRate = 1
            engine.setPlaybackRate(playbackRate)
        }
        self.context = context
        accessedConsumptionEntityID = nil
        mappedProgressCompleted = false
        if preferences.repeatMode == .one {
            preferences.repeatMode = .all
            persistPreferences()
        }
        queue.setRepeatMode(preferences.repeatMode)
        let shouldShuffle = shuffleEnabled(for: queueMode, context: context)
        if queueMode == .shuffled, shouldShuffle {
            if let trackID, queue.currentTrack?.id == trackID {
                queue.shuffleStartingWithCurrentTrack()
            } else {
                queue.shuffleAll()
            }
        } else {
            queue.setShuffled(shouldShuffle)
        }
        elapsedTime = max(0, startSeconds.isFinite ? startSeconds : 0)
        resolvedTrackDuration = 0
        isPlaybackAdvancing = false
        loadedTrackID = nil
        currentTrackRequestedAt = nil
        resumesWhenPlaybackBecomesAvailable = false
        isPlaying = false
        publishNowPlayingState()
        persistState()
        return activeQueueID
    }

    @discardableResult
    public func appendUpcomingTracks(_ tracks: [MusicTrack], to queueID: UUID) -> Bool {
        guard queueID == activeQueueID else { return false }
        let previousCount = queue.tracks.count
        let couldGoNext = queue.canGoNext
        let previousRepeatMode = queue.repeatMode
        queue.appendUpcomingTracks(tracks)
        guard queue.tracks.count != previousCount else { return true }
        syncRepeatPreferenceFromQueue()
        if queue.canGoNext != couldGoNext || queue.repeatMode != previousRepeatMode {
            publishNowPlayingState()
        }
        return true
    }

    public func finishQueueExpansion(_ queueID: UUID) {
        guard queueID == activeQueueID else { return }
        persistState()
    }

    public func resume() {
        guard currentTrack != nil else { return }
        if context?.usesMappedProgress == true { mappedProgressCompleted = false }
        guard prepareCurrentTrack() else {
            resumesWhenPlaybackBecomesAvailable = !service.isPlaybackAvailable
            return
        }
        resumesWhenPlaybackBecomesAvailable = false
        errorMessage = nil
        engine.play()
        isPlaying = true
        beginCurrentConsumption()
        publishNowPlayingState()
        persistProgress()
    }

    public func pause() {
        resumesWhenPlaybackBecomesAvailable = false
        engine.pause()
        reportOutgoingPosition(stopsActivity: true)
        isPlaying = false
        isPlaybackAdvancing = false
        publishNowPlayingState()
        persistProgress()
    }

    /// Stops optimistic playback state when the platform player rejects or cannot start a stream.
    public func handlePlaybackFailed() {
        guard currentTrack != nil else { return }
        engine.pause()
        reportOutgoingPosition(stopsActivity: true)
        isPlaying = false
        isPlaybackAdvancing = false
        errorMessage = "This track could not be played."
        publishNowPlayingState()
        persistProgress()
    }

    public func clearPlayback() {
        reportOutgoingPosition(stopsActivity: true)
        resetPlaybackState()
    }

    public func discardPlaybackState() {
        pendingPlaybackReport?.cancel()
        pendingPlaybackReport = nil
        resetPlaybackState()
    }

    private func resetPlaybackState() {
        engine.pause()
        queue = MusicQueue(tracks: [])
        activeQueueID = UUID()
        musicDetailID = nil
        isPlaying = false
        errorMessage = nil
        context = nil
        elapsedTime = 0
        resolvedTrackDuration = 0
        isPlaybackAdvancing = false
        lastPersistedElapsedTime = 0
        mappedProgressCompleted = false
        playbackRate = 1
        loadedTrackID = nil
        currentTrackRequestedAt = nil
        resumesWhenPlaybackBecomesAvailable = false
        consumptionActivityClock = ConsumptionActivityClock()
        accessedConsumptionEntityID = nil
        engine.setPlaybackRate(playbackRate)
        stateStore?.clear()
        publishNowPlayingState()
    }

    /// Applies a variable playback rate when the queue capability permits it.
    public func setPlaybackRate(_ rate: Float) {
        guard context?.supportsPlaybackRate == true,
            rate.isFinite
        else { return }
        playbackRate = min(max(rate, 0.5), 3)
        engine.setPlaybackRate(playbackRate)
        publishNowPlayingState()
    }

    public func seek(to seconds: Double) {
        if context?.usesMappedProgress == true { mappedProgressCompleted = false }
        elapsedTime = max(0, seconds)
        lastProgressFileTime = nil
        engine.seek(to: elapsedTime)
        reportCurrentConsumption()
        persistProgress()
    }

    /// Seeks to `offset` inside the entry playing: its chapter, else its file.
    public func seek(toEntryOffset offset: Double) {
        seek(to: entryPosition(atFileTime: elapsedTime).start + max(0, offset))
    }

    public func skipToNext() {
        if let nextChapter {
            skipWithinFile(to: nextChapter.startSeconds)
            return
        }
        reportOutgoingPosition()
        let skippedTrack = currentTrack
        let skippedPosition = elapsedTime
        guard queue.advance(reason: .user) != nil else { return }
        syncRepeatPreferenceFromQueue()
        reportQuickSkipIfNeeded(track: skippedTrack, positionSeconds: skippedPosition)
        elapsedTime = 0
        startCurrentTrack()
        persistState()
    }

    public func skipToPrevious() {
        if let chapterStart = previousChapterStart(at: elapsedTime) {
            skipWithinFile(to: chapterStart)
            return
        }
        reportOutgoingPosition()
        guard queue.movePrevious() != nil else { return }
        syncRepeatPreferenceFromQueue()
        // Stepping back into a chaptered file starts its last chapter, like the previous track.
        elapsedTime = playsChapters ? MusicChapterSpan.spans(of: currentTrack).last?.startSeconds ?? 0 : 0
        startCurrentTrack()
        persistState()
    }

    public func skipToUpcomingTrack(id trackID: UUID, startSeconds: Double = 0, occurrenceID: UUID? = nil) {
        reportOutgoingPosition()
        let skippedTrack = currentTrack
        let skippedPosition = elapsedTime
        guard queue.moveToUpcomingTrack(id: trackID, occurrenceID: occurrenceID) != nil else { return }
        syncRepeatPreferenceFromQueue()
        reportQuickSkipIfNeeded(track: skippedTrack, positionSeconds: skippedPosition)
        elapsedTime = max(0, startSeconds)
        startCurrentTrack()
        persistState()
    }

    /// Plays a queued entry: a chapter of the file playing seeks; anything else loads its file.
    public func skipToUpcomingEntry(_ entry: MusicQueueEntry) {
        if entry.track.id == currentTrack?.id, let chapter = entry.chapter {
            skipWithinFile(to: chapter.startSeconds)
            return
        }
        skipToUpcomingTrack(
            id: entry.track.id,
            startSeconds: entry.chapter?.startSeconds ?? 0,
            occurrenceID: entry.occurrenceID
        )
    }

    /// Where Previous lands inside the current file from `fileTime`: the chapter playing restarts once
    /// it has played past the restart threshold, otherwise the previous chapter starts. Nil when
    /// Previous leaves the file, or the file plays whole.
    func previousChapterStart(at fileTime: Double) -> Double? {
        let chapters = currentChapters
        guard let chapter = MusicChapterSpan.span(in: chapters, at: fileTime) else { return nil }
        if fileTime - chapter.startSeconds > MusicChapterSpan.restartThresholdSeconds {
            return chapter.startSeconds
        }
        return chapter.index > 0 ? chapters[chapter.index - 1].startSeconds : nil
    }

    /// A user skip between chapters of one file is a seek: the file keeps playing without reloading.
    /// Like a skip between files, it ends repeat-one.
    private func skipWithinFile(to seconds: Double) {
        if queue.repeatMode == .one { setRepeatMode(.all) }
        seek(to: seconds)
        publishNowPlayingState()
    }

    /// Repeat-one replays the chapter playing: when playback runs from inside a chapter past its end,
    /// the chapter's start; otherwise nil. Only consecutive progress reports close together count as
    /// playback, so a seek across a chapter end never replays the chapter it left.
    private func repeatedChapterStart(from previous: Double?, to current: Double) -> Double? {
        guard queue.repeatMode == .one,
            let previous,
            current > previous,
            current - previous <= Self.continuousProgressWindow,
            let chapter = MusicChapterSpan.span(in: currentChapters, at: previous),
            let end = chapter.endSeconds,
            previous < end,
            current >= end
        else { return nil }
        return chapter.startSeconds
    }

    /// Book progress and chapter navigation depend on immutable source order.
    public var canEditMusicQueue: Bool {
        !playsChapters && context?.usesMappedProgress != true
    }

    /// Insert a playable song after the current occurrence, preserving the playhead.
    public func playNext(_ track: MusicTrack) {
        enqueue([track], next: true)
    }

    /// Append a playable song. The first addition prepares a paused queue.
    public func addToQueue(_ track: MusicTrack) {
        enqueue([track], next: false)
    }

    /// Insert a playlist in order immediately after the current song.
    public func playNext(_ tracks: [MusicTrack]) {
        enqueue(tracks, next: true)
    }

    /// Append a playlist without replacing playback. An empty queue starts paused in playlist order.
    public func addToQueue(_ tracks: [MusicTrack]) {
        enqueue(tracks, next: false)
    }

    private func enqueue(_ tracks: [MusicTrack], next: Bool) {
        guard canEditMusicQueue, tracks.contains(where: \.isPlayable) else { return }
        guard currentTrack != nil else {
            preparePlayback(tracks: tracks, queueMode: .ordered)
            return
        }
        queue.enqueue(tracks, next: next)
        syncRepeatPreferenceFromQueue()
        queueChanged()
    }

    /// Replay history immediately, leaving the rest of Up Next in place.
    public func replay(_ track: MusicTrack) {
        guard canEditMusicQueue, track.isPlayable, currentTrack != nil else { return }
        queue.enqueue(track, next: true)
        skipToNext()
    }

    /// Remove pending songs and reject late library batches without interrupting playback.
    public func clearUpcomingTracks() {
        guard canEditMusicQueue, currentTrack != nil else { return }
        // Invalidate any library expansion still arriving in the background.
        activeQueueID = UUID()
        queue.clearUpcomingTracks()
        queueChanged()
    }

    /// Remove only the selected upcoming occurrence. Stale entries have no effect.
    public func removeUpcomingEntry(_ entry: MusicQueueEntry) {
        guard canEditMusicQueue, queue.removeUpcomingEntry(entry) else { return }
        queueChanged()
    }

    /// Move an upcoming occurrence by a signed number of rows within Up Next.
    public func moveUpcomingEntry(_ entry: MusicQueueEntry, by offset: Int) {
        guard canEditMusicQueue, queue.moveUpcomingEntry(entry, by: offset) else { return }
        queueChanged()
    }

    private func queueChanged() {
        publishNowPlayingState()
        persistState()
    }

    public func moveUpcomingTrack(id trackID: UUID, before destinationID: UUID) {
        guard canEditMusicQueue, queue.moveUpcomingTrack(id: trackID, before: destinationID) else { return }
        publishNowPlayingState()
        persistState()
    }

    public func moveUpcomingTrack(id trackID: UUID, after destinationID: UUID) {
        guard canEditMusicQueue, queue.moveUpcomingTrack(id: trackID, after: destinationID) else { return }
        publishNowPlayingState()
        persistState()
    }

    public func setRepeatMode(_ mode: MusicRepeatMode) {
        queue.setRepeatMode(mode)
        preferences.repeatMode = mode
        persistPreferences()
        publishNowPlayingState()
        persistState()
    }

    public func cycleRepeatMode() {
        var nextQueue = queue
        nextQueue.cycleRepeatMode()
        setRepeatMode(nextQueue.repeatMode)
    }

    private func syncRepeatPreferenceFromQueue() {
        guard preferences.repeatMode != queue.repeatMode else { return }
        preferences.repeatMode = queue.repeatMode
        persistPreferences()
    }

    public func setShuffleEnabled(_ enabled: Bool) {
        guard context?.preservesQueueOrder != true else { return }
        queue.setShuffled(enabled)
        preferences.isShuffled = enabled
        persistPreferences()
        publishNowPlayingState()
        persistState()
    }

    public func clearHistory() {
        queue.clearHistory()
        persistState()
    }

    public func handlePlaybackEnded() async {
        guard let completedTrack = currentTrack else { return }
        let usesMappedProgress = context?.usesMappedProgress == true
        let completedMappedProgress = usesMappedProgress && queue.orderedTracks.last?.id == completedTrack.id
        let completedDuration = reportingTrackDuration
        let completedPosition = completedDuration ?? elapsedTime

        if usesMappedProgress {
            mappedProgressCompleted = completedMappedProgress
            reportMappedProgress(
                completed: completedMappedProgress,
                trackOffsetSeconds: completedPosition,
                stopsActivity: completedMappedProgress
            )
        } else {
            reportMusicProgress(track: completedTrack, stopsActivity: true)
            enqueuePlaybackReport { service in
                try? await service.recordEntityConsumptionEvent(
                    id: completedTrack.id,
                    kind: .completed,
                    positionSeconds: completedPosition,
                    durationSeconds: completedDuration,
                    sessionID: nil
                )
            }
        }

        if queue.advance(reason: .playbackEnded) != nil {
            // Repeat-one keeps the same file; a chaptered file replays its last chapter, not the file.
            let repeatsFile = queue.repeatMode == .one
            elapsedTime = repeatsFile ? currentChapters.last?.startSeconds ?? 0 : 0
            startCurrentTrack()
        } else {
            musicDetailID = nil
            isPlaying = false
            isPlaybackAdvancing = false
            publishNowPlayingState()
        }

        persistState()
        if !usesMappedProgress { await flushPendingPlaybackReports() }
    }

    public func restoreIfNeeded() {
        guard !didAttemptRestoration else { return }
        didAttemptRestoration = true
        guard let restoration = stateStore?.load(), !restoration.tracks.isEmpty else { return }
        let restoredQueue = MusicQueue(restoration: restoration)
        guard let restoredTrack = restoredQueue.currentTrack else {
            stateStore?.clear()
            return
        }
        context = restoration.context
        mappedProgressCompleted = restoration.mappedProgressCompleted ?? false
        queue = restoredQueue
        activeQueueID = UUID()
        musicDetailID = nil
        let restoredElapsedTime = restoredTrack.id == restoration.currentTrackID ? restoration.elapsedTime : 0
        elapsedTime = restoredElapsedTime
        resolvedTrackDuration = 0
        isPlaybackAdvancing = false
        lastPersistedElapsedTime = restoredElapsedTime
        _ = prepareCurrentTrack()
        isPlaying = false
        publishNowPlayingState()
    }

    public func playbackServiceDidConnect() {
        guard currentTrack != nil else { return }
        let shouldResume = resumesWhenPlaybackBecomesAvailable
        guard prepareCurrentTrack() else { return }
        resumesWhenPlaybackBecomesAvailable = false
        if shouldResume {
            engine.play()
            isPlaying = true
            beginCurrentConsumption()
        }
        publishNowPlayingState()
    }

    func playbackServiceDidDisconnect() {
        guard currentTrack != nil else { return }
        pause()
        loadedTrackID = nil
        currentTrackRequestedAt = nil
    }

    public func updateElapsedTime(_ seconds: Double) {
        updatePlaybackProgress(
            elapsedTime: seconds,
            duration: nil,
            isAdvancing: isPlaying
        )
    }

    public func updatePlaybackProgress(
        elapsedTime seconds: Double,
        duration: Double?,
        isAdvancing: Bool
    ) {
        guard seconds.isFinite, seconds >= 0 else { return }
        let previousFileTime = lastProgressFileTime
        lastProgressFileTime = isPlaying && isAdvancing ? seconds : nil
        if isPlaying, isAdvancing, let replayStart = repeatedChapterStart(from: previousFileTime, to: seconds) {
            seek(to: replayStart)
            return
        }
        elapsedTime = seconds
        if let duration, duration.isFinite, duration > 0 {
            resolvedTrackDuration = duration
        }

        let isActivelyAdvancing = isPlaying && isAdvancing
        if isActivelyAdvancing {
            beginCurrentConsumption(startActivity: true)
        } else if isPlaybackAdvancing {
            reportCurrentConsumption(stopsActivity: true)
            isPlaybackAdvancing = false
            persistProgress()
            return
        }
        isPlaybackAdvancing = isActivelyAdvancing
        // Only playback moves saved progress. An item loading while paused or restored reports zero
        // and then settles on its saved spot; saving either would overwrite newer progress recorded
        // elsewhere. Seeks and pauses save explicitly.
        guard isActivelyAdvancing, abs(seconds - lastPersistedElapsedTime) >= 5 else { return }
        reportCurrentConsumption()
        persistProgress()
    }

    public func flushPendingPlaybackReports() async {
        await pendingPlaybackReport?.value
    }

    public func flushMappedProgress() async {
        if isPlaybackAdvancing {
            reportMappedProgress(completed: false, stopsActivity: true)
            persistProgress()
        }
        await flushPendingPlaybackReports()
    }

    /// Persists the current generic audio progress even when the presentation surface is idle.
    public func persistProgressHeartbeat() {
        guard isPlaybackAdvancing, currentTrack != nil else { return }
        reportCurrentConsumption()
        persistProgress()
    }

    /// Runs the host-owned progress heartbeat for the lifetime of the playback composition.
    public func runProgressHeartbeat() async {
        while !Task.isCancelled {
            do {
                try await Task.sleep(for: .seconds(10))
            } catch {
                return
            }
            persistProgressHeartbeat()
        }
    }

    public func resumeMappedProgressActivity() {
        guard isPlaybackAdvancing, context?.usesMappedProgress == true else { return }
        consumptionActivityClock.start(at: playbackClock.now)
    }

    public func setMappedProgressCompletionState(_ completed: Bool) {
        guard context?.usesMappedProgress == true else { return }
        if completed {
            reportCurrentConsumption(stopsActivity: true)
        }
        mappedProgressCompleted = completed
        if completed {
            engine.pause()
            isPlaying = false
            isPlaybackAdvancing = false
            publishNowPlayingState()
            persistProgress()
        }
    }

    private func startCurrentTrack() {
        guard currentTrack != nil else {
            isPlaying = false
            publishNowPlayingState()
            return
        }
        resolvedTrackDuration = 0
        isPlaybackAdvancing = false
        lastProgressFileTime = nil
        consumptionActivityClock = ConsumptionActivityClock()
        loadedTrackID = nil
        currentTrackRequestedAt = nil
        guard prepareCurrentTrack() else {
            resumesWhenPlaybackBecomesAvailable = !service.isPlaybackAvailable
            isPlaying = false
            publishNowPlayingState()
            return
        }

        resumesWhenPlaybackBecomesAvailable = false
        errorMessage = nil
        engine.play()
        isPlaying = true
        beginCurrentConsumption()
        publishNowPlayingState()
    }

    private func prepareCurrentTrack() -> Bool {
        guard let currentTrack else { return false }
        guard currentTrack.isPlayable else { return false }
        guard service.isPlaybackAvailable else { return false }
        guard let url = service.audioStreamURL(for: currentTrack.id) else {
            errorMessage = "This track does not have a playable stream."
            loadedTrackID = nil
            return false
        }
        guard loadedTrackID != currentTrack.id else { return true }
        engine.load(url: url)
        currentTrackRequestedAt = playbackClock.now
        engine.setPlaybackRate(playbackRate)
        if elapsedTime > 0 { engine.seek(to: elapsedTime) }
        loadedTrackID = currentTrack.id
        return true
    }

    private func publishNowPlayingState() {
        onNowPlayingStateChanged?()
    }

    private func shuffleEnabled(
        for queueMode: MusicQueueStartMode,
        context: MusicPlaybackContext?
    ) -> Bool {
        guard context?.preservesQueueOrder != true else { return false }

        switch queueMode {
        case .preferred:
            return preferences.isShuffled
        case .ordered:
            preferences.isShuffled = false
        case .shuffled:
            preferences.isShuffled = true
        }
        persistPreferences()
        return preferences.isShuffled
    }

    private func persistPreferences() {
        stateStore?.savePreferences(preferences)
    }

    private func persistState() {
        defer { lastPersistedElapsedTime = elapsedTime }
        guard let stateStore else { return }
        guard !queue.tracks.isEmpty else {
            stateStore.clear()
            return
        }
        stateStore.save(
            MusicPlaybackRestoration(
                queue: queue,
                elapsedTime: elapsedTime,
                context: context,
                mappedProgressCompleted: mappedProgressCompleted
            )
        )
    }

    private func persistProgress() {
        defer { lastPersistedElapsedTime = elapsedTime }
        guard let stateStore, !queue.tracks.isEmpty else { return }
        stateStore.saveProgress(
            MusicPlaybackProgressCheckpoint(
                currentTrackID: currentTrack?.id,
                elapsedTime: elapsedTime,
                mappedProgressCompleted: mappedProgressCompleted
            )
        )
    }

    private func reportMappedProgress(
        completed: Bool,
        trackOffsetSeconds: Double? = nil,
        stopsActivity: Bool = false
    ) {
        guard let context,
            context.usesMappedProgress,
            let ownerID = context.playbackOwnerEntityID,
            let currentTrack,
            completed || !mappedProgressCompleted
        else { return }

        let offset = trackOffsetSeconds ?? elapsedTime
        let request: EntityProgressUpdateRequest
        if context.reportsListeningCheckpoints {
            // Every heartbeat reports the exact physical position, paired chapter or not; the
            // server keeps the listening checkpoint and places the owner's cursor from it.
            request = .listening(
                BookListeningPositionRequest(
                    trackEntityID: currentTrack.id,
                    markerID: nil,
                    offsetSeconds: offset.isFinite ? max(0, offset) : 0
                ),
                completed: completed ? true : nil,
                activitySeconds: reportedActivitySeconds(stopsActivity: stopsActivity)
            )
        } else {
            guard
                let duration = reportingTrackDuration,
                let mapping = context.progressMappings?.last(where: {
                    $0.itemID == currentTrack.id
                        && $0.containsSourceOffset(offset, duration: duration)
                })
            else {
                if stopsActivity { _ = consumptionActivityClock.stop(at: playbackClock.now) }
                return
            }
            request = LegacyAudioProgressMappingResolver().progressRequest(
                mapping: mapping,
                offsetSeconds: offset,
                durationSeconds: duration,
                activitySeconds: reportedActivitySeconds(stopsActivity: stopsActivity),
                completed: completed,
                includesBookListeningPosition: context.playbackOwnerEntityKind == .book
            )
        }
        enqueuePlaybackReport { service in
            try? await service.reportEntityProgress(
                id: ownerID,
                request: request
            )
        }
    }

    private func reportedActivitySeconds(stopsActivity: Bool) -> Double? {
        stopsActivity
            ? consumptionActivityClock.stop(at: playbackClock.now)
            : isPlaybackAdvancing
                ? consumptionActivityClock.take(at: playbackClock.now)
                : nil
    }

    /// Reports where the outgoing item stopped. A paused item reported its position when it paused and
    /// a restored one has not moved, so only an item that is still playing reports it again.
    private func reportOutgoingPosition(stopsActivity: Bool = false) {
        guard isPlaybackAdvancing else { return }
        reportCurrentConsumption(stopsActivity: stopsActivity)
    }

    private func reportCurrentConsumption(stopsActivity: Bool = false) {
        if context?.usesMappedProgress == true {
            reportMappedProgress(completed: false, stopsActivity: stopsActivity)
        } else {
            reportMusicProgress(track: currentTrack, stopsActivity: stopsActivity)
        }
    }

    private func beginCurrentConsumption(startActivity: Bool = false) {
        guard let currentTrack else { return }
        let entityID =
            context?.usesMappedProgress == true
            ? context?.playbackOwnerEntityID
            : currentTrack.id
        guard let entityID else { return }

        if accessedConsumptionEntityID != entityID {
            let sessionID = UUID().uuidString.lowercased()
            accessedConsumptionEntityID = entityID
            let usesMappedProgress = context?.usesMappedProgress == true
            let position = elapsedTime
            let duration = reportingTrackDuration
            enqueuePlaybackReport { service in
                try? await service.recordEntityConsumptionEvent(
                    id: entityID,
                    kind: .accessed,
                    positionSeconds: usesMappedProgress ? nil : position,
                    durationSeconds: usesMappedProgress ? nil : duration,
                    sessionID: sessionID
                )
            }
        }

        if startActivity {
            consumptionActivityClock.start(at: playbackClock.now)
        }
    }

    private func reportMusicProgress(
        track: MusicTrack?,
        stopsActivity: Bool
    ) {
        guard context?.usesMappedProgress != true, let track else {
            if stopsActivity { _ = consumptionActivityClock.stop(at: playbackClock.now) }
            return
        }
        let activitySeconds = reportedActivitySeconds(stopsActivity: stopsActivity)
        let position = elapsedTime
        enqueuePlaybackReport { service in
            try? await service.updateEntityConsumption(
                id: track.id,
                positionSeconds: position,
                activitySeconds: activitySeconds,
                completed: nil
            )
        }
    }

    private func reportQuickSkipIfNeeded(track: MusicTrack?, positionSeconds: Double) {
        guard context?.preservesQueueOrder != true,
            let track,
            let currentTrackRequestedAt,
            positionSeconds <= Self.quickSkipThreshold,
            playbackClock.now - currentTrackRequestedAt <= Self.quickSkipThreshold
        else { return }

        enqueuePlaybackReport { service in
            try? await service.recordEntityConsumptionEvent(
                id: track.id,
                kind: .skipped,
                positionSeconds: positionSeconds,
                durationSeconds: track.duration,
                sessionID: nil
            )
        }
    }

    private func enqueuePlaybackReport(
        _ operation: @escaping @MainActor @Sendable (any MusicPlaybackServicing) async -> Void
    ) {
        let previous = pendingPlaybackReport
        let service = self.service
        pendingPlaybackReport = Task {
            await previous?.value
            await operation(service)
        }
    }

    private var reportingTrackDuration: Double? {
        let duration =
            resolvedTrackDuration > 0
            ? resolvedTrackDuration
            : currentTrack?.duration ?? 0
        return duration.isFinite && duration > 0 ? duration : nil
    }
}
