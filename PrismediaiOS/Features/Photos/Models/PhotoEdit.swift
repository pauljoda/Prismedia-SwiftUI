import Foundation
import Observation

/// Changes to several photos together. Nothing is saved until ``save(with:)``, and each part is forgotten as
/// soon as it was saved, so that trying again after an error never repeats one.
@Observable
@MainActor
final class PhotoEdit {
    enum Rating: Hashable {
        case unchanged
        case set(Int?)
    }

    /// What the summary has to describe.
    struct SummaryRequest: Hashable {
        let minutes: Int
        let attempt: Int
    }

    /// Furthest that dates can be moved, in minutes. The server accepts no more.
    nonisolated static let furthestMove = 100 * 366 * 24 * 60

    let photos: [EntityThumbnail]
    /// Minutes by which the dates move.
    private(set) var shift = 0
    /// Date for photos that all have none.
    var takenAt: LocalDateTime?
    /// Goes back to the dates, or places, in the files.
    var usesFileDates = false
    var usesFilePlaces = false
    var place: PhotoPlace?
    /// Whether a new place also goes to photos that have one.
    var replacesPlaces = false
    var rating = Rating.unchanged

    private(set) var summary: PhotoSelectionSummary?
    private(set) var isSaving = false
    /// Whether any part was saved.
    private(set) var hasSaved = false
    private(set) var errorMessage: String?

    private var tags: [PhotoTag]?
    /// Chosen tags by the name they are compared with.
    private var tagChoices: [String: (name: String, isOn: Bool)] = [:]
    private var addedTags: [String] = []
    private var described: SummaryRequest?
    private var attempt = 0

    init(photos: [EntityThumbnail]) {
        self.photos = photos
    }

    var photoIDs: [UUID] { photos.map(\.id) }

    var tagRows: [PhotoTagRow] {
        let total = photos.count
        let known = (tags ?? []).map { tag in
            let isOn = tagChoices[Self.key(tag.name)]?.isOn ?? (tag.count >= total ? true : nil)
            return PhotoTagRow(name: tag.name, count: isOn.map { $0 ? total : 0 } ?? tag.count, isOn: isOn)
        }
        return known
            + addedTags.compactMap { tagChoices[$0] }.filter(\.isOn)
            .map { PhotoTagRow(name: $0.name, count: total, isOn: true) }
    }

    /// Time of the earliest photo once moved.
    var firstTakenAt: LocalDateTime? { summary?.firstTakenAt?.adding(minutes: shift) }

    /// The day the earliest photo moves to, when it is another one.
    var newDay: LocalDay? {
        guard !usesFileDates, let before = summary else { return nil }
        guard before.firstTakenAt != nil else { return takenAt?.day }
        return firstTakenAt?.day == before.firstTakenAt?.day ? nil : firstTakenAt?.day
    }

    /// The rating that all photos share, if they do.
    var sharedRating: Int?? {
        if case .set(let rating) = rating { return .some(rating) }
        let ratings = Set(photos.map(\.rating))
        return ratings.count == 1 ? ratings.first : nil
    }

    /// Whether some photos have a place and others do not, so that a new one can fill in what is missing.
    var keepsPlaces: Bool {
        guard let summary else { return false }
        return 0 < summary.placedCount && summary.placedCount < summary.count
    }

    var hasChanges: Bool {
        !tagChoices.isEmpty || changesDates || usesFilePlaces || place != nil || rating != .unchanged
    }

    /// Whether everything that is shown about the photos has arrived.
    var isReady: Bool { tags != nil && described == summaryRequest }

    var summaryRequest: SummaryRequest { SummaryRequest(minutes: usesFileDates ? 0 : shift, attempt: attempt) }

    private var changesDates: Bool {
        usesFileDates || (summary?.datedCount == 0 ? takenAt != nil : shift != 0)
    }

    // MARK: - Reading

    func loadTags(with service: any PhotoEditing) async {
        do {
            tags = try await service.tags(of: photoIDs).tags
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    func loadSummary(with service: any PhotoEditing) async {
        let request = summaryRequest
        do {
            let summary = try await service.describe(photoIDs, movedBy: request.minutes)
            guard !Task.isCancelled else { return }
            self.summary = summary
            described = request
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    // MARK: - Choosing

    /// Steps a tag through every photo, none, and, where only some have it, back to as it was.
    func toggle(_ row: PhotoTagRow) {
        let key = Self.key(row.name)
        guard let before = tags?.first(where: { Self.key($0.name) == key }) else { return remove(added: key) }
        let startsMixed = before.count < photos.count
        let next: Bool? =
            switch row.isOn {
            case nil: true
            case true?: false
            case false?: startsMixed ? nil : true
            }
        tagChoices[key] = next == nil || (!startsMixed && next == true) ? nil : (before.name, next == true)
    }

    func addTag(_ name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Self.key(name)
        guard !key.isEmpty else { return }
        if let before = tags?.first(where: { Self.key($0.name) == key }) {
            tagChoices[key] = before.count >= photos.count ? nil : (before.name, true)
        } else if tagChoices.updateValue((name, true), forKey: key) == nil {
            addedTags.append(key)
        }
    }

    private func remove(added key: String) {
        tagChoices[key] = nil
        addedTags.removeAll { $0 == key }
    }

    func moveDates(by minutes: Int) {
        shift = min(max(minutes, -Self.furthestMove), Self.furthestMove)
    }

    /// Moves the dates so that the earliest photo is at a given time.
    func moveFirst(to time: LocalDateTime) {
        guard let first = summary?.firstTakenAt else { return }
        moveDates(by: first.minutes(to: time))
    }

    // MARK: - Saving

    /// Saves every change. Dates come last, because they decide whether a suggested place still fits and must
    /// not move again when another part failed.
    ///
    /// - Returns: Whether everything was saved.
    func save(with service: any PhotoEditing) async -> Bool {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            try await saveTags(with: service)
            try await savePlace(with: service)
            if case .set(let rating) = rating {
                try await service.rate(photoIDs, rating)
                self.rating = .unchanged
                hasSaved = true
            }
            return try await saveDates(with: service)
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func saveTags(with service: any PhotoEditing) async throws {
        guard !tagChoices.isEmpty else { return }
        try await service.updateTags(
            of: photoIDs,
            adding: tagChoices.values.filter(\.isOn).map(\.name).sorted(),
            removing: tagChoices.values.filter { !$0.isOn }.map(\.name).sorted())
        hasSaved = true
        tags = tagRows.filter { $0.count > 0 }.map { PhotoTag(id: UUID(), name: $0.name, count: $0.count) }
        tagChoices = [:]
        addedTags = []
    }

    private func savePlace(with service: any PhotoEditing) async throws {
        if usesFilePlaces {
            try await service.setPlace(of: photoIDs, to: nil, onlyMissing: false)
        } else if let place {
            try await service.setPlace(of: photoIDs, to: place, onlyMissing: keepsPlaces && !replacesPlaces)
        } else {
            return
        }
        usesFilePlaces = false
        place = nil
        hasSaved = true
    }

    private func saveDates(with service: any PhotoEditing) async throws -> Bool {
        guard changesDates else { return true }
        if usesFileDates {
            try await service.setDate(of: photoIDs, to: nil)
        } else if let first = summary?.firstTakenAt {
            guard try await service.moveDates(of: photoIDs, from: first, by: shift) else {
                // Someone else changed the dates, or an earlier try did arrive. They are shown as they are now.
                shift = 0
                attempt += 1
                hasSaved = true
                errorMessage = String(localized: "The dates had already changed")
                return false
            }
        } else {
            try await service.setDate(of: photoIDs, to: takenAt)
        }
        usesFileDates = false
        shift = 0
        takenAt = nil
        hasSaved = true
        return true
    }

    private static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
