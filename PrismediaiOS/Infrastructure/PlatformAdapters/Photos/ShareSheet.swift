#if os(iOS)
    import SwiftUI
    import UIKit

    /// The system's share sheet for files.
    struct ShareSheet: UIViewControllerRepresentable {
        let files: [URL]

        func makeUIViewController(context: Context) -> UIActivityViewController {
            UIActivityViewController(activityItems: files, applicationActivities: nil)
        }

        func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
    }
#endif
