#if os(iOS)
    import SwiftUI

    /// When the photos that are being edited were taken. Photos that have dates move by the same amount.
    struct PhotoEditDatesSection: View {
        @Bindable var edit: PhotoEdit

        var body: some View {
            Section {
                if let summary = edit.summary {
                    if !edit.usesFileDates {
                        if let first = edit.firstTakenAt {
                            Stepper {
                                LabeledContent("Shift") {
                                    Text(PhotoDateText.shift(edit.shift)).monospacedDigit()
                                }
                            } onIncrement: {
                                edit.moveDates(by: edit.shift + 60)
                            } onDecrement: {
                                edit.moveDates(by: edit.shift - 60)
                            }
                            .accessibilityValue(PhotoDateText.shift(edit.shift))
                            picker(summary.count == 1 ? "Taken" : "First Photo", first, edit.moveFirst)
                            if edit.shift != 0 {
                                Button("Undo Shift", systemImage: "arrow.uturn.backward") { edit.moveDates(by: 0) }
                            }
                        } else if let takenAt = edit.takenAt {
                            picker("Taken", takenAt) { edit.takenAt = $0 }
                            Button("Leave Without Date", systemImage: "xmark") { edit.takenAt = nil }
                        } else {
                            Button("Set Date", systemImage: "calendar") { edit.takenAt = .now() }
                        }
                    }
                    if summary.enteredDateCount > 0 {
                        Toggle(
                            summary.count == 1 ? "Use Date in File" : "Use Dates in Files", isOn: $edit.usesFileDates)
                    }
                } else if edit.errorMessage == nil {
                    ProgressView().frame(maxWidth: .infinity)
                }
            } header: {
                HStack {
                    Text("Date and Time")
                    Spacer()
                    if let summary = edit.summary, 0 < summary.datedCount, summary.datedCount < summary.count {
                        Text("\(summary.count - summary.datedCount) without")
                    }
                }
            }
        }

        private func picker(
            _ title: LocalizedStringKey, _ time: LocalDateTime, _ change: @escaping (LocalDateTime) -> Void
        ) -> some View {
            DatePicker(
                title,
                selection: Binding {
                    time.date
                } set: {
                    change(LocalDateTime(date: $0))
                }
            )
            // The times of photos name no time zone, so they are shown as they are.
            .environment(\.timeZone, LocalDateTime.timeZone)
        }
    }

    #if DEBUG
        #Preview("Edit Photo Dates") {
            @Previewable @State var edit = PhotoEdit(photos: Array(PhotosPreviewLibrary.photos.prefix(4)))
            PhotosPreview { _ in
                Form { PhotoEditDatesSection(edit: edit) }
                    .task { await edit.loadSummary(with: PhotosPreviewService()) }
            }
        }
    #endif
#endif
