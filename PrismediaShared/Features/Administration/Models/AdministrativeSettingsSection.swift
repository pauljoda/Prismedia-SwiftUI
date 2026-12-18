import Foundation

public struct AdministrativeSettingsSection: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let description: String
    public let systemImageName: String
    public let groups: [AdministrativeSettingsGroup]
    public let includesTranscodeCacheActions: Bool
    public let includesDatabaseBackupActions: Bool
}

extension AdministrativeSettingsSection {
    /// Search descriptors only. A stored path, token or other configured value is never indexed.
    /// Keep edited controls mounted until their own Save or Cancel resolves the draft.
    func matchingGroups(_ query: String, keeping drafts: Set<String> = []) -> [AdministrativeSettingsGroup] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return groups }
        return groups.compactMap { group in
            if group.label.localizedStandardContains(term) || group.key.localizedStandardContains(term) {
                return group
            }
            let visible = group.settings.filter { setting in
                drafts.contains(setting.key)
                    || [setting.label, setting.description, setting.key].contains { $0.localizedStandardContains(term) }
            }
            guard !visible.isEmpty else { return nil }
            return .init(key: group.key, label: group.label, description: group.description,
                         order: group.order, settings: visible)
        }
    }

    func matchesTitle(_ term: String) -> Bool {
        term.isEmpty || title.localizedStandardContains(term) || description.localizedStandardContains(term)
    }
}
