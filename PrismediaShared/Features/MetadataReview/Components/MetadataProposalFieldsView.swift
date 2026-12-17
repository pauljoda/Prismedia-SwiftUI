import SwiftUI

#if os(iOS) || os(macOS)
    struct MetadataProposalFieldsView: View {
        @Environment(\.artworkPrimaryAccent) private var artworkPrimaryAccent
        let proposal: AdministrativeEntityMetadataProposal
        let selection: Binding<MetadataReviewSelection>?
        let currentValues: [MetadataReviewField: String]
        let protectedFields: Set<MetadataReviewField>
        let excludedFields: Set<MetadataReviewField>
        @State private var isExpanded: Bool
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize

        init(
            proposal: AdministrativeEntityMetadataProposal,
            selection: Binding<MetadataReviewSelection>?,
            currentValues: [MetadataReviewField: String],
            protectedFields: Set<MetadataReviewField> = [],
            excludedFields: Set<MetadataReviewField> = []
        ) {
            self.proposal = proposal
            self.selection = selection
            _isExpanded = State(initialValue: !currentValues.isEmpty)
            self.currentValues = currentValues
            self.protectedFields = protectedFields
            self.excludedFields = excludedFields
        }

        var body: some View {
            DisclosureGroup(isExpanded: $isExpanded) {
                VStack(spacing: 0) {
                    ForEach(visibleFields, id: \.self) { field in
                        fieldRow(field)
                        if field != visibleFields.last { Divider() }
                    }
                }
            } label: {
                MetadataReviewSectionLabel(
                    title: "Metadata", systemImage: "list.bullet.rectangle", summary: selectionSummary
                )
            }
            .accessibilityIdentifier("metadata-review.fields")
        }

        private var visibleFields: [MetadataReviewField] {
            MetadataReviewField.allCases.filter {
                !excludedFields.contains($0)
                    && !MetadataReviewPolicy.fieldValue($0, in: proposal).isEmpty
            }
        }

        private var selectionSummary: String {
            guard let selection else { return "\(visibleFields.count) fields" }
            let selected = selection.wrappedValue.selectedFieldsByProposal[proposal.proposalID] ?? []
            return "\(selected.intersection(visibleFields).subtracting(protectedFields).count) of \(visibleFields.count) selected"
        }

        private func fieldRow(_ field: MetadataReviewField) -> some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                if protectedFields.contains(field) {
                    Label("\(field.label) · Protected", systemImage: "lock.fill")
                        .font(.subheadline.weight(.medium))
                    fieldDescription(field)
                } else if let selection {
                    Toggle(isOn: fieldBinding(field, selection: selection)) {
                        Text(field.label)
                            .font(.subheadline.weight(.medium))
                    }
                    .toggleStyle(.switch)
                    .tint(artworkPrimaryAccent)
                    .padding(.trailing, PrismediaSpacing.small)
                    .accessibilityLabel("Apply \(field.label)")
                    fieldDescription(field)
                } else {
                    fieldDescription(field)
                }
            }
            .padding(.vertical, PrismediaSpacing.small)
        }

        private func fieldDescription(_ field: MetadataReviewField) -> some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                if selection == nil {
                    Text(field.label)
                        .font(.subheadline.weight(.medium))
                }
                let proposed = MetadataReviewPolicy.fieldValue(field, in: proposal)
                if let current = currentValues[field], !current.isEmpty {
                    if current == proposed {
                        value("Unchanged", current)
                    } else {
                        comparisonLayout {
                            value("Current", current)
                            value("Proposed", proposed, emphasized: !protectedFields.contains(field))
                        }
                    }
                } else {
                    value("Proposed", proposed, emphasized: !protectedFields.contains(field))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        private var comparisonLayout: AnyLayout {
            if horizontalSizeClass == .compact || dynamicTypeSize.isAccessibilitySize {
                return AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.small))
            }
            return AnyLayout(HStackLayout(alignment: .top, spacing: PrismediaSpacing.large))
        }

        private func value(_ title: String, _ text: String, emphasized: Bool = false) -> some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                Text(title).font(.caption.weight(.medium))
                    .foregroundStyle(PrismediaColor.textSecondary)
                Text(text)
                    .font(.callout)
                    .foregroundStyle(emphasized ? PrismediaColor.textPrimary : PrismediaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }

        private func fieldBinding(
            _ field: MetadataReviewField,
            selection: Binding<MetadataReviewSelection>
        ) -> Binding<Bool> {
            Binding(
                get: {
                    selection.wrappedValue.selectedFieldsByProposal[proposal.proposalID]?
                        .contains(field) == true
                },
                set: { isSelected in
                    var fields = selection.wrappedValue.selectedFieldsByProposal[proposal.proposalID] ?? []
                    if isSelected { fields.insert(field) } else { fields.remove(field) }
                    selection.wrappedValue.selectedFieldsByProposal[proposal.proposalID] = fields
                }
            )
        }
    }

    #if DEBUG
        #Preview("Selectable Metadata") {
            @Previewable @State var selection = MetadataReviewPolicy.seededSelection(
                for: MetadataReviewPreviewFixtures.proposal)
            PreviewShell {
                MetadataProposalFieldsView(
                    proposal: MetadataReviewPreviewFixtures.proposal,
                    selection: $selection,
                    currentValues: [.title: "The Arrival"]
                )
                .padding()
            }
        }
    #endif
#endif
