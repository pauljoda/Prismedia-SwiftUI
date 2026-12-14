#if os(iOS)
    import SwiftUI

    /// Where the photos that are being edited were taken.
    struct PhotoEditPlaceSection: View {
        @Bindable var edit: PhotoEdit
        let service: any PhotoEditing

        var body: some View {
            Section {
                if !edit.usesFilePlaces {
                    NavigationLink {
                        PhotoPlacePicker(service: service, selected: edit.place) { edit.place = $0 }
                    } label: {
                        if let place = edit.place { Text(place.label) } else { Text("Choose a Town") }
                    }
                    .accessibilityIdentifier("photos.edit.place")
                    if edit.place == nil, let place = edit.summary?.suggestion.place {
                        Button {
                            edit.place = place
                        } label: {
                            Label {
                                Text("Use \(place.label)")
                                Group {
                                    if let minutes = edit.summary?.suggestion.minutesApart {
                                        Text("Suggested, \(minutes) min apart")
                                    } else {
                                        Text("Suggested")
                                    }
                                }
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(PrismediaColor.textSecondary)
                            } icon: {
                                Image(systemName: "location")
                            }
                        }
                    }
                    if edit.place != nil, edit.keepsPlaces, let summary = edit.summary {
                        Toggle("Replace \(summary.placedCount) Existing", isOn: $edit.replacesPlaces)
                    }
                }
                if let summary = edit.summary, summary.enteredPlaceCount > 0 {
                    Toggle(
                        summary.count == 1 ? "Use Place in File" : "Use Places in Files", isOn: $edit.usesFilePlaces)
                }
            } header: {
                HStack {
                    Text("Place")
                    Spacer()
                    if let summary = edit.summary, edit.keepsPlaces {
                        Text("\(summary.placedCount) of \(summary.count)")
                    }
                }
            }
        }
    }

    #if DEBUG
        #Preview("Edit Photo Places") {
            @Previewable @State var edit = PhotoEdit(photos: Array(PhotosPreviewLibrary.photos.prefix(4)))
            PhotosPreview { _ in
                NavigationStack { Form { PhotoEditPlaceSection(edit: edit, service: PhotosPreviewService()) } }
                    .task { await edit.loadSummary(with: PhotosPreviewService()) }
            }
        }
    #endif
#endif
