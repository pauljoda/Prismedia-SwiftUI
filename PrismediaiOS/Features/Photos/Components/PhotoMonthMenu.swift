#if os(iOS)
    import SwiftUI

    /// An alternative to dragging the timeline. Only months present in the current results appear.
    struct PhotoMonthMenu: View {
        let marks: [PhotoMark]
        let jump: (CGFloat) -> Void

        var body: some View {
            Menu("Jump to Month", systemImage: "calendar") {
                Section("Jump to Month") {
                    if marks.count <= 12 {
                        choices(marks)
                    } else {
                        let years = Dictionary(grouping: marks, by: { $0.month?.year })
                        ForEach(years.keys.compactMap { $0 }.sorted(by: >), id: \.self) { year in
                            Menu(String(year)) {
                                choices(years[year] ?? [])
                            }
                        }
                        if let undated = years[nil] { choices(undated) }
                    }
                }
            }
            .accessibilityIdentifier("photos.jump-month")
        }

        private func choices(_ months: [PhotoMark]) -> some View {
            ForEach(months, id: \.month) { mark in
                Button {
                    jump(mark.top)
                } label: {
                    Text("\(PhotoDateText.month(mark.month)) · \(mark.count.formatted())")
                }
            }
        }
    }

    #if DEBUG
        #Preview("Jump to Month") {
            PhotoMonthMenu(marks: [
                PhotoMark(month: LocalMonth(year: 2026, month: 8), count: 24, top: 0, bottom: 600),
                PhotoMark(month: nil, count: 4, top: 620, bottom: 960),
            ]) { _ in }
        }
    #endif
#endif
