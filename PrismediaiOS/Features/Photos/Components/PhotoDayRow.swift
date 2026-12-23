import SwiftUI

/// One row of a day's photos.
struct PhotoDayRow<Menu: View>: View {
    let row: PhotoRow
    let section: PhotoSection
    let gap: CGFloat
    let store: PhotoTimelineStore
    let selection: PhotoSelection
    /// Whether the menu offers to take photos out of the album that is shown.
    let canRemove: Bool
    let open: (Int) -> Void
    let toggle: (Int, PhotoDay) -> Void
    @ViewBuilder let menu: (EntityThumbnail, Int, PhotoDay) -> Menu

    var body: some View {
        let frames = PhotoDaysLayout.frames(of: row, in: section, gap: gap)
        ZStack(alignment: .topLeading) {
            ForEach(row.positions, id: \.self) { position in
                let frame = frames[position - row.positions.lowerBound]
                let photo = store.photo(at: position)
                PhotoTile(
                    photo: photo,
                    size: CGSize(width: frame.width, height: row.height),
                    isSelecting: selection.isActive,
                    isSelected: selection.contains(photo?.id)
                )
                .photoTile(at: position, of: store)
                .onTapGesture {
                    if selection.isActive { toggle(position, section.day) } else { open(position) }
                }
                .contextMenu { if let photo, !selection.isActive { menu(photo, position, section.day) } }
                .offset(x: frame.left)
            }
        }
        .frame(width: section.width, height: row.height, alignment: .topLeading)
    }
}

/// Scrolling leaves rows that stay on the page alone. Their photos and what is picked are observed.
extension PhotoDayRow: Equatable {
    nonisolated static func == (left: Self, right: Self) -> Bool {
        left.row == right.row && left.section == right.section && left.gap == right.gap
            && left.canRemove == right.canRemove && left.store === right.store && left.selection === right.selection
    }
}
