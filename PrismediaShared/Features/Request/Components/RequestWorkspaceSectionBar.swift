import SwiftUI

#if os(iOS) || os(macOS)
    struct RequestWorkspaceSectionBar: View {
        @Binding var selection: RequestWorkspaceSection

        var body: some View {
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    HStack(spacing: PrismediaSpacing.large) {
                        ForEach(RequestWorkspaceSection.allCases) { candidate in
                            let selected = selection == candidate
                            Button {
                                selection = candidate
                            } label: {
                                Label(candidate.title, systemImage: candidate.systemImage)
                                    .font(.subheadline.weight(selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? PrismediaColor.textPrimary : PrismediaColor.textSecondary)
                                    .frame(minHeight: PrismediaLayout.minimumHitTarget)
                                    .overlay(alignment: .bottom) {
                                        if selected {
                                            Rectangle().fill(PrismediaColor.materialSpectrumViolet)
                                                .frame(height: PrismediaLayout.selectionBorder)
                                        }
                                    }
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .id(candidate)
                        }
                    }
                    .padding(.horizontal, PrismediaSpacing.large)
                }
                .scrollIndicators(.hidden)
                .clipped()
                .onChange(of: selection, initial: true) { _, section in reader.scrollTo(section) }
                .accessibilityIdentifier("request.section")
            }
        }
    }

    #if DEBUG
        #Preview("Request Section Bar") {
            @Previewable @State var selection = RequestWorkspaceSection.discover

            RequestWorkspaceSectionBar(selection: $selection)
                .background(PrismediaColor.background)
        }
    #endif
#endif
