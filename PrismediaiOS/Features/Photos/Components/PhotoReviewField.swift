#if os(iOS)
    import SwiftUI

    /// Enters the date or the place that a photo lacks.
    struct PhotoReviewField: View {
        let subject: PhotoReviewSubject
        let perform: (PhotoReviewAction) -> Void

        var body: some View {
            Group {
                if subject.setsDate {
                    DatePicker(
                        "Taken",
                        selection: Binding {
                            subject.date.date
                        } set: {
                            perform(.date(LocalDateTime(date: $0)))
                        }
                    )
                    .environment(\.timeZone, LocalDateTime.timeZone)
                } else {
                    Button {
                        perform(.choosePlace)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                                Text(subject.place?.label ?? String(localized: "Choose a Town"))
                                    .foregroundStyle(
                                        subject.place == nil
                                            ? PrismediaColor.textSecondary : PrismediaColor.textPrimary)
                                if subject.isPlaceSuggested {
                                    Text(suggestionSource)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(PrismediaColor.textSecondary)
                                }
                            }
                            Spacer()
                            Image(systemName: "magnifyingglass").foregroundStyle(PrismediaColor.textSecondary)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, PrismediaSpacing.large)
            .frame(minHeight: 52)
            .background(PrismediaColor.controlFill, in: .rect(cornerRadius: PrismediaRadius.control))
        }

        private var suggestionSource: LocalizedStringKey {
            if let minutesApart = subject.minutesApart { return "Suggested, \(minutesApart) min apart" }
            return "Suggested, same as the last one"
        }
    }

    #if DEBUG
        #Preview("Photo Review Fields") {
            PhotosPreview { _ in
                VStack {
                    PhotoReviewField(subject: PhotosPreviewLibrary.subject(setsDate: true)) { _ in }
                    PhotoReviewField(subject: PhotosPreviewLibrary.subject(setsPlace: true)) { _ in }
                }
            }
        }
    #endif
#endif
