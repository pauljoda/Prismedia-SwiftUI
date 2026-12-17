import SwiftUI

/// A device that backs its photos up, with how many it has sent and when it last did.
struct PhotoDeviceRow: View {
    let device: PhotoAlbum

    var body: some View {
        HStack(spacing: PrismediaSpacing.medium) {
            Image(systemName: "iphone")
                .font(.title3)
                .foregroundStyle(PrismediaColor.textSecondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                Text(device.title).font(.subheadline.weight(.semibold))
                if let location = device.location {
                    Text(location).font(.footnote).foregroundStyle(PrismediaColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: PrismediaSpacing.small)
            VStack(alignment: .trailing, spacing: PrismediaSpacing.extraExtraSmall) {
                Text(device.photoCount, format: .number).font(.subheadline.monospacedDigit())
                if let date = device.lastBackupAt {
                    Text(date, format: .relative(presentation: .named))
                        .font(.footnote)
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
            }
        }
        .padding(PrismediaSpacing.medium)
        .background(PrismediaColor.groupedContentBackground, in: .rect(cornerRadius: PrismediaRadius.control))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Device") {
        PhotosPreview { _ in PhotoDeviceRow(device: PhotosPreviewLibrary.albums[3]) }
    }
#endif
