import SwiftUI

/// Chooses the days whose photos the map shows.
struct PhotoMapDatesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var chosen: PhotoDayRange?
    /// Days with photos, oldest first.
    let days: [PhotoMapOverview.Day]
    let onChoose: (PhotoDayRange?) -> Void
    private let initial: PhotoDayRange?

    init(days: [PhotoMapOverview.Day], chosen: PhotoDayRange?, onChoose: @escaping (PhotoDayRange?) -> Void) {
        self.days = days
        self.onChoose = onChoose
        initial = chosen
        _chosen = State(initialValue: chosen)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PhotoDayBarsView(days: days, years: initial, chosen: $chosen)
                        .padding(.vertical, PrismediaSpacing.small)
                }
                Section {
                    if let range = chosen ?? all {
                        picker("From", range.first) { PhotoDayRange(first: $0, last: max($0, range.last)) }
                        picker("To", range.last) { PhotoDayRange(first: min($0, range.first), last: $0) }
                    }
                }
                if chosen != nil {
                    Button("All Time", systemImage: "calendar") { finish(nil) }
                }
            }
            .navigationTitle("Dates")
            .prismediaInlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    PrismediaToolbarActionButton("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    PrismediaToolbarActionButton("Show", systemImage: "checkmark") { finish(chosen) }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var all: PhotoDayRange? {
        guard let first = days.first, let last = days.last else { return nil }
        return PhotoDayRange(first: first.date, last: last.date)
    }

    private func picker(
        _ title: LocalizedStringKey, _ day: LocalDay, _ range: @escaping (LocalDay) -> PhotoDayRange
    ) -> some View {
        DatePicker(
            title,
            selection: Binding {
                day.date
            } set: {
                chosen = range(LocalDateTime(date: $0).day)
            },
            displayedComponents: .date
        )
        .environment(\.timeZone, LocalDateTime.timeZone)
    }

    private func finish(_ days: PhotoDayRange?) {
        onChoose(days)
        dismiss()
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Map Dates") {
        PhotosPreview { _ in
            PhotoMapDatesSheet(
                days: (1...12).map { .init(date: LocalDay(year: 2026, month: $0, day: 5), count: $0 * 7) }, chosen: nil
            ) { _ in }
        }
    }
#endif
