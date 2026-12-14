import SwiftUI

/// One rule of a smart album: what it looks at and what it asks for.
struct PhotoRuleRow: View {
    let rule: PhotoRule
    let libraries: [PhotoLibrary]

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                Text(title).foregroundStyle(PrismediaColor.textPrimary)
                if let detail {
                    Text(detail).font(.footnote).foregroundStyle(PrismediaColor.textSecondary)
                }
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(PrismediaColor.textSecondary)
        }
    }

    private var title: String {
        switch rule {
        case .condition(let condition): condition.field?.title ?? condition.fieldCode
        case .group(let group): group.match.title
        }
    }

    private var symbol: String {
        switch rule {
        case .condition(let condition): condition.field?.symbol ?? "lock"
        case .group: "square.stack.3d.up"
        }
    }

    private var detail: String? {
        switch rule {
        case .condition(let condition):
            if condition.field == nil { return String(localized: "Can Only Be Changed on the Web") }
            return PhotoRuleText.detail(condition, libraries: libraries)
        case .group(let group):
            let details = group.rules.map { rule in
                switch rule {
                case .condition(let condition):
                    PhotoRuleText.detail(condition, libraries: libraries) ?? condition.field?.title
                        ?? condition.fieldCode
                case .group(let group): group.match.title
                }
            }
            return details.isEmpty ? nil : details.joined(separator: " · ")
        }
    }
}

#if DEBUG
    #Preview("Photo Rule Rows") {
        PreviewShell {
            List {
                PhotoRuleRow(
                    rule: .condition(PhotoRuleCondition(.tags, .isAny, .texts(["hiking", "beach"]))), libraries: [])
                PhotoRuleRow(rule: .condition(PhotoRuleCondition(.takenAt)), libraries: [])
                PhotoRuleRow(rule: .condition(PhotoRuleCondition(.favorite)), libraries: [])
                PhotoRuleRow(
                    rule: .condition(PhotoRuleCondition(.fileSize, .above, .number(10_485_760))), libraries: [])
            }
        }
    }
#endif
