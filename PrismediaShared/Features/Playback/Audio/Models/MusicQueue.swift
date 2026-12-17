import Foundation

/// Deterministic queue policy, independent from any platform playback engine.
public struct MusicQueue: Equatable, Sendable {
    private static let historyLimit = 100

    public private(set) var tracks: [MusicTrack]
    public private(set) var position: Int
    public private(set) var repeatMode: MusicRepeatMode = .off
    public private(set) var isShuffled = false
    public private(set) var history: [MusicQueueHistoryEntry] = []

    private(set) var order: [Int]
    private var occurrenceIDs: [UUID]
    private var nextHistorySequence: UInt64 = 0

    public init(
        tracks: [MusicTrack],
        startingAt trackID: UUID? = nil,
        history: [MusicQueueHistoryEntry] = []
    ) {
        let playableTracks = tracks.filter(\.isPlayable)
        self.tracks = playableTracks
        occurrenceIDs = playableTracks.map { _ in UUID() }
        order = Array(playableTracks.indices)
        position =
            trackID
            .flatMap { id in playableTracks.firstIndex { $0.id == id } }
            ?? (playableTracks.isEmpty ? -1 : 0)
        let playableHistory = history.filter { $0.track.isPlayable }
        self.history = Array(playableHistory.suffix(Self.historyLimit))
        nextHistorySequence = (playableHistory.map(\.sequence).max() ?? 0) + (playableHistory.isEmpty ? 0 : 1)
    }

    public init(restoration: MusicPlaybackRestoration) {
        let restoredTracks = restoration.tracks.filter(\.isPlayable)
        let restoredOrder: [Int]
        if restoration.context?.preservesQueueOrder == true {
            restoredOrder = Array(restoredTracks.indices)
        } else if let indexes = restoration.playbackOrder,
            restoredTracks.count == restoration.tracks.count,
            indexes.count == restoration.orderedTrackIDs.count,
            Set(indexes).count == indexes.count,
            zip(indexes, restoration.orderedTrackIDs).allSatisfy({ index, id in
                restoredTracks.indices.contains(index) && restoredTracks[index].id == id
            })
        {
            restoredOrder = indexes
        } else {
            // Older snapshots identify songs only by media ID.
            var indexesByID = Dictionary(grouping: restoredTracks.indices.reversed()) { restoredTracks[$0].id }
            let matched = restoration.orderedTrackIDs.compactMap { indexesByID[$0]?.popLast() }
            let seen = Set(matched)
            restoredOrder = matched + restoredTracks.indices.filter { !seen.contains($0) }
        }
        let restoredPosition: Int
        if let index = restoration.playbackPosition, restoredOrder.indices.contains(index),
            restoredTracks[restoredOrder[index]].id == restoration.currentTrackID
        {
            restoredPosition = index
        } else {
            restoredPosition = restoredOrder.firstIndex { restoredTracks[$0].id == restoration.currentTrackID }
                ?? (restoredOrder.isEmpty ? -1 : 0)
        }
        tracks = restoredTracks
        occurrenceIDs = restoredTracks.map { _ in UUID() }
        order = restoredOrder
        position = restoredPosition
        repeatMode = restoration.repeatMode
        isShuffled = restoration.context?.preservesQueueOrder == true ? false : restoration.isShuffled
        history = Array((restoration.history ?? []).filter { $0.track.isPlayable }.suffix(Self.historyLimit))
        nextHistorySequence = (history.map(\.sequence).max() ?? 0) + (history.isEmpty ? 0 : 1)
    }

    public var currentTrack: MusicTrack? {
        guard order.indices.contains(position) else { return nil }
        return tracks[order[position]]
    }

    /// Tracks in the same order playback will visit them.
    public var orderedTracks: [MusicTrack] {
        order.map { tracks[$0] }
    }

    public var upNextTracks: [MusicTrack] {
        guard order.indices.contains(position) else { return [] }
        return order.dropFirst(position + 1).map { tracks[$0] }
    }

    public func upNextTracks(limit: Int) -> [MusicTrack] {
        guard limit > 0, order.indices.contains(position) else { return [] }
        return order.dropFirst(position + 1).prefix(limit).map { tracks[$0] }
    }

    public var canGoNext: Bool {
        guard currentTrack != nil else { return false }
        return position < order.count - 1 || repeatMode != .off
    }

    public var canGoPrevious: Bool {
        guard currentTrack != nil else { return false }
        return !history.isEmpty || position > 0 || repeatMode != .off
    }

    public mutating func setRepeatMode(_ mode: MusicRepeatMode) {
        repeatMode = mode
    }

    public mutating func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    @discardableResult
    public mutating func advance(reason: MusicQueueAdvanceReason) -> MusicTrack? {
        guard currentTrack != nil else { return nil }

        if reason == .playbackEnded, repeatMode == .one {
            return currentTrack
        }

        if reason == .user {
            promoteRepeatOneToAll()
        }

        if position < order.count - 1 {
            appendCurrentTrackToHistory()
            position += 1
            return currentTrack
        }

        guard repeatMode == .all else { return nil }
        appendCurrentTrackToHistory()
        position = 0
        return currentTrack
    }

    @discardableResult
    public mutating func movePrevious() -> MusicTrack? {
        guard currentTrack != nil else { return nil }
        promoteRepeatOneToAll()

        if let previous = history.popLast(),
            let previousTrackIndex = order.prefix(position).last(where: { tracks[$0].id == previous.track.id })
                ?? tracks.firstIndex(where: { $0.id == previous.track.id })
        {
            if let previousPosition = order.firstIndex(of: previousTrackIndex) {
                position = previousPosition
            } else {
                order.insert(previousTrackIndex, at: 0)
                position = 0
            }
            return currentTrack
        }

        if position > 0 {
            position -= 1
            return currentTrack
        }

        guard repeatMode == .all else { return nil }
        position = order.count - 1
        return currentTrack
    }

    public mutating func setShuffled(_ enabled: Bool) {
        var generator = SystemRandomNumberGenerator()
        setShuffled(enabled, using: &generator)
    }

    /// A fresh shuffle may start with an explicitly chosen song. Include the
    /// rest of this selection even if it was heard in an earlier queue.
    mutating func shuffleStartingWithCurrentTrack() {
        guard order.indices.contains(position) else { return }
        let first = order[position]
        order = [first] + tracks.indices.filter { $0 != first }.shuffled()
        position = 0
        isShuffled = true
    }

    public mutating func shuffleAll() {
        var generator = SystemRandomNumberGenerator()
        shuffleAll(using: &generator)
    }

    public mutating func shuffleAll<R: RandomNumberGenerator>(
        using generator: inout R
    ) {
        order = Array(tracks.indices)
        order.shuffle(using: &generator)
        position = order.isEmpty ? -1 : 0
        isShuffled = true
    }

    public mutating func setShuffled<R: RandomNumberGenerator>(
        _ enabled: Bool,
        using generator: inout R
    ) {
        guard enabled != isShuffled, order.indices.contains(position) else { return }
        let currentNaturalIndex = order[position]

        if enabled {
            // History can contain another copy of a song explicitly queued again.
            let playedIDs = Set(history.map(\.track.id))
            let playedIndexes = Set(order.prefix(position).filter { playedIDs.contains(tracks[$0].id) })
            var remaining = tracks.indices.filter {
                $0 != currentNaturalIndex && !playedIndexes.contains($0)
            }
            remaining.shuffle(using: &generator)
            order = [currentNaturalIndex] + remaining
            position = 0
        } else {
            order = [currentNaturalIndex] + tracks.indices.filter { $0 > currentNaturalIndex }
            position = 0
        }

        isShuffled = enabled
    }

    public mutating func appendUpcomingTracks(_ newTracks: [MusicTrack]) {
        var existingIDs = Set(tracks.map(\.id))
        let uniqueTracks = newTracks.filter { $0.isPlayable && existingIDs.insert($0.id).inserted }
        guard !uniqueTracks.isEmpty else { return }
        promoteRepeatOneToAll()

        let firstNewIndex = tracks.count
        tracks += uniqueTracks
        occurrenceIDs += uniqueTracks.map { _ in UUID() }
        order += firstNewIndex..<tracks.count
    }

    var upcomingEntries: [MusicQueueEntry] {
        order.dropFirst(position + 1).map {
            MusicQueueEntry(track: tracks[$0], chapter: nil, occurrenceID: occurrenceIDs[$0])
        }
    }

    /// Explicit additions allow repeats, unlike background library expansion.
    mutating func enqueue(_ track: MusicTrack, next: Bool) {
        enqueue([track], next: next)
    }

    /// Insert a playlist as a single block so both playback order and unshuffled order stay intact.
    mutating func enqueue(_ additions: [MusicTrack], next: Bool) {
        let playable = additions.filter(\.isPlayable)
        guard !playable.isEmpty, currentTrack != nil else { return }
        promoteRepeatOneToAll()
        // Play Next belongs after the current occurrence in both orders. Otherwise
        // turning shuffle off during the insertion would discard the rest of the album.
        let slot = next ? order[position] + 1 : tracks.count
        if slot < tracks.count {
            for index in order.indices where order[index] >= slot { order[index] += playable.count }
        }
        order.insert(contentsOf: slot..<(slot + playable.count), at: next ? position + 1 : order.count)
        tracks.insert(contentsOf: playable, at: slot)
        occurrenceIDs.insert(contentsOf: playable.map { _ in UUID() }, at: slot)
    }

    private func upcomingIndex(of entry: MusicQueueEntry) -> Int? {
        order.indices.dropFirst(position + 1).first {
            occurrenceIDs[order[$0]] == entry.occurrenceID
        }
    }

    mutating func moveUpcomingEntry(_ entry: MusicQueueEntry, by offset: Int) -> Bool {
        guard let source = upcomingIndex(of: entry),
            offset >= position + 1 - source, offset < order.count - source, offset != 0
        else { return false }
        let index = order.remove(at: source)
        order.insert(index, at: source + offset)
        return true
    }

    mutating func removeUpcomingEntry(_ entry: MusicQueueEntry) -> Bool {
        guard let index = upcomingIndex(of: entry) else { return false }
        removeTracks(at: [order[index]])
        return true
    }

    mutating func clearUpcomingTracks() {
        removeTracks(at: Set(order.dropFirst(position + 1)))
    }

    /// Also update natural order so a later shuffle change cannot resurrect removed songs.
    private mutating func removeTracks(at removed: Set<Int>) {
        guard !removed.isEmpty else { return }
        let retained = tracks.indices.filter { !removed.contains($0) }
        let indexes = Dictionary(uniqueKeysWithValues: zip(retained, retained.indices))
        order = order.compactMap { indexes[$0] }
        tracks = retained.map { tracks[$0] }
        occurrenceIDs = retained.map { occurrenceIDs[$0] }
    }

    public mutating func recordCurrentTrackInHistory() {
        appendCurrentTrackToHistory()
    }

    public mutating func clearHistory() {
        history.removeAll()
    }

    @discardableResult
    public mutating func moveToUpcomingTrack(id trackID: UUID, occurrenceID: UUID? = nil) -> MusicTrack? {
        guard
            let destination = order.indices.first(where: { index in
                index > position && tracks[order[index]].id == trackID
                    && (occurrenceID == nil || occurrenceIDs[order[index]] == occurrenceID)
            })
        else { return nil }

        promoteRepeatOneToAll()
        appendCurrentTrackToHistory()
        position = destination
        return currentTrack
    }

    @discardableResult
    public mutating func moveUpcomingTrack(id trackID: UUID, before destinationID: UUID) -> Bool {
        guard trackID != destinationID,
            let source = order.indices.first(where: { index in
                index > position && tracks[order[index]].id == trackID
            }),
            order.indices.contains(where: { index in
                index > position && tracks[order[index]].id == destinationID
            })
        else { return false }

        let movedTrackIndex = order.remove(at: source)
        guard
            let destination = order.indices.first(where: { index in
                index > position && tracks[order[index]].id == destinationID
            })
        else {
            order.insert(movedTrackIndex, at: source)
            return false
        }
        order.insert(movedTrackIndex, at: destination)
        return true
    }

    @discardableResult
    public mutating func moveUpcomingTrack(id trackID: UUID, after destinationID: UUID) -> Bool {
        guard trackID != destinationID,
            let source = order.indices.first(where: { index in
                index > position && tracks[order[index]].id == trackID
            }),
            order.indices.contains(where: { index in
                index > position && tracks[order[index]].id == destinationID
            })
        else { return false }

        let movedTrackIndex = order.remove(at: source)
        guard
            let destination = order.indices.first(where: { index in
                index > position && tracks[order[index]].id == destinationID
            })
        else {
            order.insert(movedTrackIndex, at: source)
            return false
        }
        order.insert(movedTrackIndex, at: destination + 1)
        return true
    }

    private mutating func appendCurrentTrackToHistory() {
        guard let currentTrack else { return }
        history.append(
            MusicQueueHistoryEntry(
                sequence: nextHistorySequence,
                track: currentTrack
            )
        )
        if history.count > Self.historyLimit {
            history.removeFirst(history.count - Self.historyLimit)
        }
        nextHistorySequence += 1
    }

    private mutating func promoteRepeatOneToAll() {
        guard repeatMode == .one else { return }
        repeatMode = .all
    }
}
