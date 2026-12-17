import SwiftUI

#if os(iOS) || os(macOS)
    struct MetadataProposalReviewView: View {
        let proposal: AdministrativeEntityMetadataProposal
        let showsHeader: Bool
        let headerSubtitle: String?
        let fallbackArtworkPath: String?
        let selection: Binding<MetadataReviewSelection>?
        let currentValues: [MetadataReviewField: String]
        let protectedFields: Set<MetadataReviewField>
        let selectedProposalIDs: Set<String>
        let selectableProposalIDs: Set<String>
        let identifyingProposalIDs: Set<String>
        let childrenTitle: String
        let displayedChildren: [AdministrativeEntityMetadataProposal]?
        let existingTagTitles: Set<String>
        let onSetProposalSelected: ((String, Bool) -> Void)?
        let onActivateProposal: ((AdministrativeEntityMetadataProposal) -> Void)?

        init(
            proposal: AdministrativeEntityMetadataProposal,
            showsHeader: Bool = true,
            headerSubtitle: String? = nil,
            fallbackArtworkPath: String? = nil,
            selection: Binding<MetadataReviewSelection>? = nil,
            currentValues: [MetadataReviewField: String] = [:],
            protectedFields: Set<MetadataReviewField> = [],
            selectedProposalIDs: Set<String> = [],
            selectableProposalIDs: Set<String> = [],
            identifyingProposalIDs: Set<String> = [],
            childrenTitle: String = "Items",
            displayedChildren: [AdministrativeEntityMetadataProposal]? = nil,
            existingTagTitles: Set<String> = [],
            onSetProposalSelected: ((String, Bool) -> Void)? = nil,
            onActivateProposal: ((AdministrativeEntityMetadataProposal) -> Void)? = nil
        ) {
            self.proposal = proposal
            self.showsHeader = showsHeader
            self.headerSubtitle = headerSubtitle
            self.fallbackArtworkPath = fallbackArtworkPath
            self.selection = selection
            self.currentValues = currentValues
            self.protectedFields = protectedFields
            self.selectedProposalIDs = selectedProposalIDs
            self.selectableProposalIDs = selectableProposalIDs
            self.identifyingProposalIDs = identifyingProposalIDs
            self.childrenTitle = childrenTitle
            self.displayedChildren = displayedChildren
            self.existingTagTitles = existingTagTitles
            self.onSetProposalSelected = onSetProposalSelected
            self.onActivateProposal = onActivateProposal
        }

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraLarge) {
                if showsHeader {
                    MetadataProposalHeaderView(
                        proposal: proposal,
                        subtitle: headerSubtitle,
                        fallbackArtworkPath: fallbackArtworkPath
                    )
                }
                MetadataProposalFieldsView(
                    proposal: proposal,
                    selection: selection,
                    currentValues: currentValues,
                    protectedFields: protectedFields,
                    excludedFields: separatelyReviewedFields
                )
                if !MetadataReviewPolicy.proposedDates(in: proposal).isEmpty {
                    Divider()
                    MetadataProposalDatesView(
                        proposal: proposal,
                        selection: selection
                    )
                }
                if let selection, !reviewableImages.isEmpty {
                    Divider()
                    MetadataArtworkPicker(proposal: proposal, selection: selection)
                }
                if let selection, !looseTags.isEmpty {
                    Divider()
                    MetadataProposalTagsView(
                        proposalID: proposal.proposalID,
                        tags: looseTags,
                        existingTagTitles: existingTagTitles,
                        selection: selection
                    )
                }
                if !children.isEmpty {
                    Divider()
                    MetadataProposalNodesView(
                        title: childrenTitle,
                        nodes: children,
                        selectedIDs: selectedProposalIDs,
                        selectableIDs: selectableProposalIDs,
                        identifyingIDs: identifyingProposalIDs,
                        onSetSelected: onSetProposalSelected,
                        onActivate: onActivateProposal
                    )
                }
                if !relationships.isEmpty {
                    Divider()
                    MetadataProposalNodesView(
                        title: "Related Metadata",
                        nodes: relationships,
                        selectedIDs: selectedProposalIDs,
                        selectableIDs: selectableProposalIDs,
                        identifyingIDs: identifyingProposalIDs,
                        startsExpanded: false,
                        onSetSelected: onSetProposalSelected,
                        onActivate: onActivateProposal
                    )
                }
            }
            .padding(PrismediaSpacing.large)
            .prismediaPanel()
            .accessibilityIdentifier("metadata-review.proposal")
        }

        private var children: [AdministrativeEntityMetadataProposal] {
            displayedChildren ?? MetadataReviewPolicy.structuralChildren(of: proposal)
        }

        private var relationships: [AdministrativeEntityMetadataProposal] {
            MetadataReviewPolicy.relationships(of: proposal).filter {
                $0.targetKind != .person || !protectedFields.contains(.credits)
            }
        }

        private var reviewableImages: [AdministrativeImageCandidate] {
            MetadataReviewPolicy.reviewableImages(in: proposal)
        }

        private var looseTags: [String] {
            let relationshipTitles = relationships.compactMap { relationship -> String? in
                guard relationship.targetKind == .tag else {
                    return nil
                }
                return relationship.patch.title
            }
            return Array(Set(proposal.patch.tags)).filter { tag in
                !relationshipTitles.contains {
                    $0.caseInsensitiveCompare(tag) == .orderedSame
                }
            }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        }

        private var separatelyReviewedFields: Set<MetadataReviewField> {
            var fields: Set<MetadataReviewField> = [.dates]
            guard selection != nil else { return fields }
            if !reviewableImages.isEmpty { fields.insert(.images) }
            if !proposal.patch.tags.isEmpty { fields.insert(.tags) }
            if relationships.contains(where: { $0.targetKind == .person }) {
                fields.insert(.credits)
            }
            if relationships.contains(where: { $0.targetKind == .studio }) {
                fields.insert(.studio)
            }
            return fields
        }
    }

    #if DEBUG
        #Preview("Proposal Review") {
            @Previewable @State var selection = MetadataReviewPolicy.seededSelection(
                for: MetadataReviewPreviewFixtures.proposal)
            PreviewShell {
                ScrollView {
                    MetadataProposalReviewView(
                        proposal: MetadataReviewPreviewFixtures.proposal,
                        selection: $selection,
                        currentValues: [.title: "The Arrival"]
                    )
                    .padding()
                }
            }
        }

        #Preview("Proposal Review · Accessibility") {
            PreviewShell {
                ScrollView {
                    MetadataProposalReviewView(proposal: MetadataReviewPreviewFixtures.proposal)
                        .padding()
                }
                .environment(\.dynamicTypeSize, .accessibility3)
            }
        }
    #endif
#endif
