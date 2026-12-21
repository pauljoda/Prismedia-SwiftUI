import Foundation
import Observation

/// One draft attachment. Closing a panel keeps it. Removing it cancels the transfer.
@MainActor @Observable
final class AssistantDraftFile: Identifiable {
    let id = UUID()
    let name: String
    var progress = 0.0
    var failed = false
    var consent: AssistantModelChoice?
    private(set) var uploaded: AssistantUpload?
    private let service: any AssistantServicing
    private var transfer: Task<Void, Never>?

    init(url: URL, temporary: Bool, service: any AssistantServicing) {
        self.name = url.lastPathComponent
        self.service = service
        transfer = Task { [weak self] in
            defer { if temporary { try? FileManager.default.removeItem(at: url) } }
            do {
                let file = try await service.upload(url) { [weak self] value in self?.progress = value }
                guard let self, !Task.isCancelled else {
                    Task { await service.discardUpload(file.id) }
                    return
                }
                self.uploaded = file
            } catch {
                self?.failed = true
            }
        }
    }

    func allowsSharing(_ option: AssistantModelOption?) -> Bool {
        guard let uploaded, let option, option.allowsAttachments == true else { return false }
        let ext = (name as NSString).pathExtension.lowercased()
        if ["txt", "srt", "vtt", "md", "csv", "json", "log"].contains(ext) { return true }
        return uploaded.bytes <= 20 * 1024 * 1024 && ["png", "jpg", "jpeg", "webp"].contains(ext)
            && (option.capabilitiesKnown == false || option.capabilities?.contains(PrismediaContractCodes.AssistantModelCapability.imageInput) == true)
    }

    func attachment(for choice: AssistantModelChoice?) -> AssistantAttachment? {
        uploaded.map { AssistantAttachment(id: $0.id, shareContent: choice != nil && consent == choice) }
    }

    func discard() {
        transfer?.cancel()
        if let uploaded { Task { [service] in await service.discardUpload(uploaded.id) } }
    }
}
