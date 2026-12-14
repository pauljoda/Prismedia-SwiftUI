#if os(iOS)
    import SwiftUI

    /// The tags of photos that are being edited. A tap puts a tag on all of them or takes it off.
    struct PhotoEditTagsSection: View {
        let edit: PhotoEdit
        let service: any PhotoEditing

        var body: some View {
            Section("Tags") {
                ForEach(edit.tagRows) { row in
                    Button {
                        edit.toggle(row)
                    } label: {
                        HStack(spacing: PrismediaSpacing.medium) {
                            Image(systemName: symbol(row))
                                .font(.title3)
                                .foregroundStyle(row.isOn == false ? PrismediaColor.textMuted : PrismediaColor.accent)
                            Text(row.name).foregroundStyle(PrismediaColor.textPrimary)
                            Spacer()
                            if row.isOn == nil {
                                Text("\(row.count) of \(edit.photos.count)")
                                    .font(.footnote.monospacedDigit())
                                    .foregroundStyle(PrismediaColor.textSecondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(row.isOn == true ? .isSelected : [])
                }
                NavigationLink {
                    PhotoTagPicker(service: service, excluded: Set(edit.tagRows.filter { $0.isOn == true }.map(\.name)))
                    {
                        edit.addTag($0)
                    }
                } label: {
                    Label("Add Tag", systemImage: "plus")
                }
                .accessibilityIdentifier("photos.edit.add-tag")
            }
        }

        private func symbol(_ row: PhotoTagRow) -> String {
            switch row.isOn {
            case true?: "checkmark.circle.fill"
            case false?: "circle"
            case nil: "minus.circle.fill"
            }
        }
    }

    #if DEBUG
        #Preview("Edit Photo Tags") {
            @Previewable @State var edit = PhotoEdit(photos: Array(PhotosPreviewLibrary.photos.prefix(4)))
            PhotosPreview { _ in
                NavigationStack { Form { PhotoEditTagsSection(edit: edit, service: PhotosPreviewService()) } }
                    .task { await edit.loadTags(with: PhotosPreviewService()) }
            }
        }
    #endif
#endif
