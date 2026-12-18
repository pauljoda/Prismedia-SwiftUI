import Foundation

public struct AdministrativeJobRun: Decodable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public let type: String
    public let status: String
    public let progress: Int
    public let message: String?
    public let targetKind: String?
    public let targetID: String?
    public let targetLabel: String?
    public let createdAt: Date
    public let startedAt: Date?
    public let finishedAt: Date?

    public init(
        id: UUID,
        type: String,
        status: String,
        progress: Int,
        message: String?,
        targetKind: String?,
        targetID: String?,
        targetLabel: String?,
        createdAt: Date,
        startedAt: Date?,
        finishedAt: Date?
    ) {
        self.id = id
        self.type = type
        self.status = status
        self.progress = progress
        self.message = message
        self.targetKind = targetKind
        self.targetID = targetID
        self.targetLabel = targetLabel
        self.createdAt = createdAt
        self.startedAt = startedAt
        self.finishedAt = finishedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, type, status, progress, message, targetKind
        case targetID = "targetId"
        case targetLabel, createdAt, startedAt, finishedAt
    }

    public var isCancellable: Bool {
        AdministrativeJobListResponse.activeStatuses.contains(status.lowercased())
            || AdministrativeJobListResponse.queuedStatuses.contains(status.lowercased())
    }
}

extension AdministrativeJobRun {
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decode(UUID.self, forKey: .id)
        type = try fields.decode(String.self, forKey: .type)
        status = try fields.decode(String.self, forKey: .status)
        progress = try PrismediaDecoding.integer(from: fields, forKey: .progress)
        message = try fields.decodeIfPresent(String.self, forKey: .message)
        targetKind = try fields.decodeIfPresent(String.self, forKey: .targetKind)
        targetID = try fields.decodeIfPresent(String.self, forKey: .targetID)
        targetLabel = try fields.decodeIfPresent(String.self, forKey: .targetLabel)
        createdAt = try fields.decode(Date.self, forKey: .createdAt)
        startedAt = try fields.decodeIfPresent(Date.self, forKey: .startedAt)
        finishedAt = try fields.decodeIfPresent(Date.self, forKey: .finishedAt)
    }

    var jobTitle: String { type.replacingOccurrences(of: "-", with: " ").capitalized }

    /// Server filtering removes private targets. Untargeted maintenance logs can still contain paths.
    var hidingMaintenanceDetails: Self {
        typealias Job = PrismediaContractCodes.JobType
        guard type == Job.libraryMaintenance || type == Job.recycleBinCleanup else { return self }
        return Self(id: id, type: type, status: status, progress: progress, message: nil,
                    targetKind: nil, targetID: nil, targetLabel: nil,
                    createdAt: createdAt, startedAt: startedAt, finishedAt: finishedAt)
    }

    func matches(_ query: String) -> Bool {
        let fields = [jobTitle, type, targetLabel, message, status, targetID, id.uuidString].compactMap { $0 }
        return query.split(whereSeparator: \.isWhitespace).allSatisfy { term in
            fields.contains { $0.localizedStandardContains(String(term)) }
        }
    }

    /// The API can queue a fresh library-wide run. Never widen a targeted task into one.
    var canRunAgain: Bool {
        typealias Job = PrismediaContractCodes.JobType
        return status == PrismediaContractCodes.JobRunStatus.failed
            && targetID == nil && targetKind == nil && targetLabel == nil
            && [Job.scanLibrary, Job.scanGallery, Job.scanBook, Job.scanComic, Job.scanAudio,
                Job.refreshCollection, Job.monitoredSearch].contains(type)
    }
}
