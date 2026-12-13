import SwiftUI

/// Explains a missing or partial photo library permission and opens the place to change it.
struct PhotoLibraryAccessRow: View {
    @Environment(\.openURL) private var openURL
    let access: PhotoLibraryAccess

    var body: some View {
        switch access {
        case .denied:
            row(Text("Prismedia can't access your photos"))
        case .limited:
            row(Text("Only the photos you selected are backed up"))
        case .undetermined, .full:
            EmptyView()
        }
    }

    private func row(_ title: Text) -> some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            Label {
                title
            } icon: {
                Image(systemName: "exclamationmark.triangle")
            }
            PrismediaButton("Open Settings", systemImage: "gear") {
                guard let url = URL(string: "app-settings:") else { return }
                openURL(url)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

#if DEBUG
    #Preview("Photo Library Access") {
        PreviewShell {
            Form {
                PhotoLibraryAccessRow(access: .denied)
                PhotoLibraryAccessRow(access: .limited)
            }
        }
    }
#endif
